-- Phase 3: Attendance Engine, Geofencing (Haversine), Selfie Storage, Security Events, and RPCs

create type public.attendance_status as enum (
  'present',
  'late',
  'incomplete',
  'absent',
  'on_leave',
  'needs_review'
);

create type public.attendance_event_type as enum (
  'check_in',
  'check_out',
  'admin_correction',
  'security_flag'
);

create table public.attendance_sessions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  scheduled_shift_id uuid not null unique references public.scheduled_shifts(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  check_in_at timestamptz,
  check_out_at timestamptz,
  late_minutes integer not null default 0 check (late_minutes >= 0),
  early_leave_minutes integer not null default 0 check (early_leave_minutes >= 0),
  overtime_minutes integer not null default 0 check (overtime_minutes >= 0),
  status public.attendance_status not null default 'incomplete',
  needs_review boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index attendance_sessions_company_idx on public.attendance_sessions(company_id, created_at desc);
create index attendance_sessions_employee_idx on public.attendance_sessions(employee_id, created_at desc);

create trigger attendance_sessions_set_updated_at
  before update on public.attendance_sessions
  for each row execute function public.set_updated_at();

create table public.attendance_events (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  attendance_session_id uuid not null references public.attendance_sessions(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  event_type public.attendance_event_type not null,
  recorded_at timestamptz not null default now(),
  client_captured_at timestamptz,
  latitude double precision,
  longitude double precision,
  gps_accuracy double precision,
  distance_from_office double precision,
  method text not null default 'gps' check (method in ('gps', 'qr_gps', 'admin')),
  device_id uuid references public.device_registrations(id) on delete set null,
  selfie_storage_path text,
  risk_flags jsonb not null default '[]'::jsonb,
  notes text,
  idempotency_key uuid unique,
  created_at timestamptz not null default now()
);

create index attendance_events_session_idx on public.attendance_events(attendance_session_id, recorded_at asc);
create index attendance_events_employee_idx on public.attendance_events(employee_id, recorded_at desc);

create table public.security_events (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  employee_id uuid references public.profiles(id) on delete set null,
  event_type text not null,
  severity text not null default 'medium' check (severity in ('low', 'medium', 'high')),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index security_events_company_idx on public.security_events(company_id, created_at desc);

-- Private Storage bucket for check-in/out selfies (90-day retention, visual HR review)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('attendance-selfies', 'attendance-selfies', false, 524288, array['image/jpeg', 'image/webp', 'image/png'])
on conflict (id) do nothing;

create policy "selfies_insert_own"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'attendance-selfies'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "selfies_select_own_or_admin"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'attendance-selfies'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select private.is_hr_or_super_admin())
    )
  );

-- Haversine distance in meters
create or replace function private.haversine_meters(
  lat1 double precision,
  lon1 double precision,
  lat2 double precision,
  lon2 double precision
)
returns double precision
language sql
immutable
set search_path = ''
as $$
  select 6371000.0 * 2.0 * asin(
    sqrt(
      power(sin(radians(lat2 - lat1) / 2.0), 2) +
      cos(radians(lat1)) * cos(radians(lat2)) *
      power(sin(radians(lon2 - lon1) / 2.0), 2)
    )
  );
$$;

-- RLS & Grants
alter table public.attendance_sessions enable row level security;
alter table public.attendance_events enable row level security;
alter table public.security_events enable row level security;

grant select on public.attendance_sessions to authenticated;
grant select on public.attendance_events to authenticated;
grant select on public.security_events to authenticated;

create policy "attendance_sessions_select_scoped"
  on public.attendance_sessions for select to authenticated
  using (
    employee_id = (select auth.uid())
    or (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and exists (
        select 1 from public.profiles p
        where p.id = attendance_sessions.employee_id
          and p.department_id = (select private.current_user_department_id())
      )
    )
  );

create policy "attendance_events_select_scoped"
  on public.attendance_events for select to authenticated
  using (
    employee_id = (select auth.uid())
    or (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and exists (
        select 1 from public.profiles p
        where p.id = attendance_events.employee_id
          and p.department_id = (select private.current_user_department_id())
      )
    )
  );

create policy "security_events_select_admin"
  on public.security_events for select to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

-- Check-in RPC
create or replace function public.check_in(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_now timestamptz := now();
  v_emp public.profiles%rowtype;
  v_company public.companies%rowtype;
  v_shift public.scheduled_shifts%rowtype;
  v_tpl public.shift_templates%rowtype;
  v_existing_event public.attendance_events%rowtype;
  v_session_id uuid;
  v_distance double precision;
  v_late_minutes integer := 0;
  v_risk_flags jsonb := '[]'::jsonb;
  v_needs_review boolean := false;
  v_status public.attendance_status;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_idempotency_key is not null then
    select * into v_existing_event from public.attendance_events where idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('success', true, 'data', jsonb_build_object('session_id', v_existing_event.attendance_session_id, 'idempotent', true), 'error', null);
    end if;
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee profile not found.'));
  end if;

  select * into v_company from public.companies where id = v_emp.company_id;
  select * into v_shift from public.scheduled_shifts where id = p_scheduled_shift_id and employee_id = v_uid and status <> 'cancelled';
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'SHIFT_NOT_FOUND', 'message', 'Scheduled shift not found.'));
  end if;

  select * into v_tpl from public.shift_templates where id = v_shift.shift_template_id;

  if v_now < (v_shift.starts_at - make_interval(mins => v_tpl.early_checkin_minutes)) or v_now > v_shift.ends_at then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_SHIFT_WINDOW', 'message', 'Check-in is outside the allowed shift time window.'));
  end if;

  if p_latitude < -90 or p_latitude > 90 or p_longitude < -180 or p_longitude > 180 then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'INVALID_COORDINATES', 'message', 'Invalid GPS coordinates.'));
  end if;

  if p_gps_accuracy is null or p_gps_accuracy <= 0 or p_gps_accuracy > v_company.max_gps_accuracy_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'POOR_GPS_ACCURACY', 'message', 'GPS accuracy is too low. Please move to an open area and retry.'));
  end if;

  v_distance := private.haversine_meters(p_latitude, p_longitude, v_company.office_latitude, v_company.office_longitude);
  if v_distance > v_company.office_radius_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_GEOFENCE', 'message', 'You are outside the office attendance area.'));
  end if;

  if exists (select 1 from public.attendance_sessions where scheduled_shift_id = p_scheduled_shift_id and check_in_at is not null) then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DUPLICATE_CHECK_IN', 'message', 'You have already checked in for this shift.'));
  end if;

  if p_is_mock_location then
    v_risk_flags := v_risk_flags || '["mock_location"]'::jsonb;
    v_needs_review := true;
  end if;

  if p_client_captured_at is not null and abs(extract(epoch from (v_now - p_client_captured_at))) > 300 then
    v_risk_flags := v_risk_flags || '["clock_skew"]'::jsonb;
    v_needs_review := true;
  end if;

  if v_now > (v_shift.starts_at + make_interval(mins => v_tpl.grace_minutes)) then
    v_late_minutes := floor(extract(epoch from (v_now - v_shift.starts_at)) / 60)::integer;
  end if;

  v_status := case
    when v_needs_review then 'needs_review'::public.attendance_status
    when v_late_minutes > 0 then 'late'::public.attendance_status
    else 'present'::public.attendance_status
  end;

  insert into public.attendance_sessions (
    company_id, scheduled_shift_id, employee_id, check_in_at, late_minutes, status, needs_review
  )
  values (
    v_emp.company_id, p_scheduled_shift_id, v_uid, v_now, v_late_minutes, v_status, v_needs_review
  )
  returning id into v_session_id;

  insert into public.attendance_events (
    company_id, attendance_session_id, employee_id, event_type, recorded_at, client_captured_at,
    latitude, longitude, gps_accuracy, distance_from_office, method, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session_id, v_uid, 'check_in', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, 'gps', p_selfie_storage_path, v_risk_flags, p_idempotency_key
  );

  if v_needs_review then
    insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
    values (
      v_emp.company_id, v_uid, 'attendance_anomaly', 'medium',
      jsonb_build_object('session_id', v_session_id, 'risk_flags', v_risk_flags, 'distance_meters', round(v_distance::numeric, 2))
    );
  end if;

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object(
      'session_id', v_session_id,
      'check_in_at', v_now,
      'status', v_status,
      'late_minutes', v_late_minutes,
      'distance_meters', round(v_distance::numeric, 2),
      'needs_review', v_needs_review
    ),
    'error', null
  );
end;
$$;

-- Check-out RPC
create or replace function public.check_out(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_now timestamptz := now();
  v_emp public.profiles%rowtype;
  v_company public.companies%rowtype;
  v_shift public.scheduled_shifts%rowtype;
  v_session public.attendance_sessions%rowtype;
  v_existing_event public.attendance_events%rowtype;
  v_distance double precision;
  v_early_leave integer := 0;
  v_risk_flags jsonb := '[]'::jsonb;
  v_needs_review boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_idempotency_key is not null then
    select * into v_existing_event from public.attendance_events where idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('success', true, 'data', jsonb_build_object('session_id', v_existing_event.attendance_session_id, 'idempotent', true), 'error', null);
    end if;
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee profile not found.'));
  end if;

  select * into v_company from public.companies where id = v_emp.company_id;
  select * into v_shift from public.scheduled_shifts where id = p_scheduled_shift_id and employee_id = v_uid;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'SHIFT_NOT_FOUND', 'message', 'Scheduled shift not found.'));
  end if;

  select * into v_session from public.attendance_sessions where scheduled_shift_id = p_scheduled_shift_id and employee_id = v_uid;
  if not found or v_session.check_in_at is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NO_CHECK_IN', 'message', 'You must check in before checking out.'));
  end if;

  if v_session.check_out_at is not null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DUPLICATE_CHECK_OUT', 'message', 'You have already checked out for this shift.'));
  end if;

  if p_gps_accuracy is null or p_gps_accuracy <= 0 or p_gps_accuracy > v_company.max_gps_accuracy_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'POOR_GPS_ACCURACY', 'message', 'GPS accuracy is too low. Please retry.'));
  end if;

  v_distance := private.haversine_meters(p_latitude, p_longitude, v_company.office_latitude, v_company.office_longitude);
  if v_distance > v_company.office_radius_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_GEOFENCE', 'message', 'You are outside the office attendance area.'));
  end if;

  if p_is_mock_location then
    v_risk_flags := v_risk_flags || '["mock_location"]'::jsonb;
    v_needs_review := true;
  end if;

  if v_now < v_shift.ends_at then
    v_early_leave := floor(extract(epoch from (v_shift.ends_at - v_now)) / 60)::integer;
  end if;

  update public.attendance_sessions
  set
    check_out_at = v_now,
    early_leave_minutes = v_early_leave,
    needs_review = v_session.needs_review or v_needs_review,
    status = case when (v_session.needs_review or v_needs_review) then 'needs_review'::public.attendance_status else v_session.status end
  where id = v_session.id;

  insert into public.attendance_events (
    company_id, attendance_session_id, employee_id, event_type, recorded_at, client_captured_at,
    latitude, longitude, gps_accuracy, distance_from_office, method, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session.id, v_uid, 'check_out', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, 'gps', p_selfie_storage_path, v_risk_flags, p_idempotency_key
  );

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object(
      'session_id', v_session.id,
      'check_out_at', v_now,
      'early_leave_minutes', v_early_leave,
      'distance_meters', round(v_distance::numeric, 2)
    ),
    'error', null
  );
end;
$$;

create or replace function public.get_my_attendance(
  p_from date default current_date - 30,
  p_to date default current_date
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', a.id,
      'scheduled_shift_id', a.scheduled_shift_id,
      'work_date', s.work_date,
      'shift_name', t.name,
      'check_in_at', a.check_in_at,
      'check_out_at', a.check_out_at,
      'late_minutes', a.late_minutes,
      'early_leave_minutes', a.early_leave_minutes,
      'overtime_minutes', a.overtime_minutes,
      'status', a.status,
      'needs_review', a.needs_review
    ) order by s.work_date desc, a.created_at desc
  ), '[]'::jsonb)
  into v_rows
  from public.attendance_sessions a
  join public.scheduled_shifts s on s.id = a.scheduled_shift_id
  join public.shift_templates t on t.id = s.shift_template_id
  where a.employee_id = v_uid
    and s.work_date between p_from and p_to;

  return jsonb_build_object('success', true, 'data', v_rows, 'error', null);
end;
$$;

create or replace function public.get_attendance_detail(p_session_id uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_session jsonb;
  v_events jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select to_jsonb(a.*) into v_session
  from public.attendance_sessions a
  where a.id = p_session_id;

  if v_session is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Attendance session not found.'));
  end if;

  select coalesce(jsonb_agg(to_jsonb(e.*) order by e.recorded_at asc), '[]'::jsonb)
  into v_events
  from public.attendance_events e
  where e.attendance_session_id = p_session_id;

  return jsonb_build_object('success', true, 'data', jsonb_build_object('session', v_session, 'events', v_events), 'error', null);
end;
$$;

revoke all on function public.check_in(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid) from public;
revoke all on function public.check_out(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid) from public;
revoke all on function public.get_my_attendance(date, date) from public;
revoke all on function public.get_attendance_detail(uuid) from public;

grant execute on function public.check_in(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid) to authenticated;
grant execute on function public.check_out(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid) to authenticated;
grant execute on function public.get_my_attendance(date, date) to authenticated;
grant execute on function public.get_attendance_detail(uuid) to authenticated;
