-- Phase 5: Security Engine (Device Binding, Dynamic QR, Security Events, and Attendance Integration)

alter table public.companies
  add column if not exists require_qr_attendance boolean not null default false,
  add column if not exists qr_expiry_seconds integer not null default 45 check (qr_expiry_seconds between 15 and 120);

create table public.qr_challenges (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  token_hash text not null unique,
  issued_by uuid references public.profiles(id) on delete set null,
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null,
  is_active boolean not null default true
);

create index qr_challenges_company_expires_idx on public.qr_challenges(company_id, expires_at desc);

create table public.qr_challenge_uses (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  challenge_id uuid not null references public.qr_challenges(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  attendance_action text not null check (attendance_action in ('check_in', 'check_out')),
  used_at timestamptz not null default now(),
  unique (challenge_id, employee_id, attendance_action)
);

create index qr_challenge_uses_challenge_idx on public.qr_challenge_uses(challenge_id);
create index qr_challenge_uses_employee_idx on public.qr_challenge_uses(employee_id);

alter table public.qr_challenges enable row level security;
alter table public.qr_challenge_uses enable row level security;

grant select on public.qr_challenges to authenticated;
grant select on public.qr_challenge_uses to authenticated;

create policy "qr_challenges_select_admin"
  on public.qr_challenges for select to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

create policy "qr_challenge_uses_select_admin"
  on public.qr_challenge_uses for select to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

-- Device Binding RPCs
create or replace function public.register_device(
  p_installation_id uuid,
  p_platform text,
  p_device_name text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_emp public.profiles%rowtype;
  v_existing public.device_registrations%rowtype;
  v_device_id uuid;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_platform not in ('android', 'ios') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Platform must be android or ios.'));
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee not found.'));
  end if;

  select * into v_existing
  from public.device_registrations
  where employee_id = v_uid and revoked_at is null
  limit 1;

  if found then
    if v_existing.installation_id = p_installation_id then
      update public.device_registrations
      set last_seen_at = now(), device_name = coalesce(nullif(trim(p_device_name), ''), device_name)
      where id = v_existing.id;

      return jsonb_build_object('success', true, 'data', jsonb_build_object('id', v_existing.id, 'status', 'existing'), 'error', null);
    else
      insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
      values (v_emp.company_id, v_uid, 'new_device_blocked', 'medium', jsonb_build_object('attempted_installation_id', p_installation_id, 'platform', p_platform));

      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DEVICE_ALREADY_REGISTERED', 'message', 'Another active device is already registered. Contact HR to revoke it first.'));
    end if;
  end if;

  insert into public.device_registrations (company_id, employee_id, installation_id, platform, device_name)
  values (v_emp.company_id, v_uid, p_installation_id, p_platform, coalesce(nullif(trim(p_device_name), ''), p_platform))
  returning id into v_device_id;

  insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
  values (v_emp.company_id, v_uid, 'new_device_registered', 'low', jsonb_build_object('device_id', v_device_id, 'platform', p_platform));

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes)
  values (v_emp.company_id, v_uid, 'register_device', 'device_registrations', v_device_id, jsonb_build_object('platform', p_platform));

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', v_device_id, 'status', 'registered'), 'error', null);
end;
$$;

create or replace function public.revoke_device(
  p_device_id uuid,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := (select auth.uid());
  v_actor public.profiles%rowtype;
  v_device public.device_registrations%rowtype;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions to revoke devices.'));
  end if;

  select * into v_device from public.device_registrations where id = p_device_id and company_id = v_actor.company_id;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Device not found.'));
  end if;

  update public.device_registrations set revoked_at = now() where id = p_device_id;

  insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
  values (v_actor.company_id, v_device.employee_id, 'device_revoked', 'medium', jsonb_build_object('device_id', p_device_id, 'reason', p_reason));

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes, reason)
  values (v_actor.company_id, v_actor_id, 'revoke_device', 'device_registrations', p_device_id, jsonb_build_object('employee_id', v_device.employee_id), p_reason);

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', p_device_id, 'revoked', true), 'error', null);
end;
$$;

-- Dynamic QR RPCs
create or replace function public.generate_qr()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := (select auth.uid());
  v_actor public.profiles%rowtype;
  v_company public.companies%rowtype;
  v_token text;
  v_hash text;
  v_now timestamptz := now();
  v_expires_at timestamptz;
  v_challenge_id uuid;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin', 'supervisor') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions to generate QR.'));
  end if;

  select * into v_company from public.companies where id = v_actor.company_id;

  update public.qr_challenges
  set is_active = false
  where company_id = v_actor.company_id and is_active = true and expires_at <= v_now;

  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  v_hash := encode(extensions.digest(v_token, 'sha256'), 'hex');
  v_expires_at := v_now + make_interval(secs => v_company.qr_expiry_seconds);

  insert into public.qr_challenges (company_id, token_hash, issued_by, issued_at, expires_at, is_active)
  values (v_actor.company_id, v_hash, v_actor_id, v_now, v_expires_at, true)
  returning id into v_challenge_id;

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object(
      'challenge_id', v_challenge_id,
      'token', v_token,
      'issued_at', v_now,
      'expires_at', v_expires_at,
      'expiry_seconds', v_company.qr_expiry_seconds
    ),
    'error', null
  );
end;
$$;

create or replace function public.validate_qr(
  p_token text,
  p_attendance_action text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_emp public.profiles%rowtype;
  v_hash text;
  v_challenge public.qr_challenges%rowtype;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_attendance_action not in ('check_in', 'check_out') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Invalid attendance action.'));
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee not found.'));
  end if;

  v_hash := encode(extensions.digest(coalesce(trim(p_token), ''), 'sha256'), 'hex');
  select * into v_challenge from public.qr_challenges where token_hash = v_hash and company_id = v_emp.company_id;

  if not found then
    insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
    values (v_emp.company_id, v_uid, 'qr_invalid', 'medium', jsonb_build_object('action', p_attendance_action));
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_INVALID', 'message', 'Invalid QR code.'));
  end if;

  if not v_challenge.is_active or now() > v_challenge.expires_at then
    insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
    values (v_emp.company_id, v_uid, 'qr_expired', 'low', jsonb_build_object('challenge_id', v_challenge.id, 'action', p_attendance_action));
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_EXPIRED', 'message', 'QR code has expired. Please scan the latest QR.'));
  end if;

  if exists (
    select 1 from public.qr_challenge_uses
    where challenge_id = v_challenge.id and employee_id = v_uid and attendance_action = p_attendance_action
  ) then
    insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
    values (v_emp.company_id, v_uid, 'qr_replay', 'high', jsonb_build_object('challenge_id', v_challenge.id, 'action', p_attendance_action));
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_REPLAY', 'message', 'QR code has already been used.'));
  end if;

  insert into public.qr_challenge_uses (company_id, challenge_id, employee_id, attendance_action)
  values (v_emp.company_id, v_challenge.id, v_uid, p_attendance_action);

  return jsonb_build_object('success', true, 'data', jsonb_build_object('challenge_id', v_challenge.id), 'error', null);
end;
$$;

-- Update check_in & check_out to support optional device binding + dynamic QR
drop function if exists public.check_in(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid);
drop function if exists public.check_out(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid);

create or replace function public.check_in(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null,
  p_installation_id uuid default null,
  p_qr_token text default null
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
  v_device_id uuid;
  v_qr_res jsonb;
  v_method text := 'gps';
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

  if p_installation_id is not null then
    select id into v_device_id from public.device_registrations
    where employee_id = v_uid and installation_id = p_installation_id and revoked_at is null
    limit 1;
    if v_device_id is null then
      insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
      values (v_emp.company_id, v_uid, 'device_not_authorized', 'high', jsonb_build_object('installation_id', p_installation_id));
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DEVICE_NOT_AUTHORIZED', 'message', 'This device is not registered or has been revoked.'));
    end if;
    update public.device_registrations set last_seen_at = v_now where id = v_device_id;
  end if;

  if v_company.require_qr_attendance or coalesce(trim(p_qr_token), '') <> '' then
    if coalesce(trim(p_qr_token), '') = '' then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_REQUIRED', 'message', 'Dynamic QR scan is required for attendance.'));
    end if;
    v_qr_res := public.validate_qr(p_qr_token, 'check_in');
    if (v_qr_res->>'success')::boolean is not true then
      return v_qr_res;
    end if;
    v_method := 'qr_gps';
  end if;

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
    latitude, longitude, gps_accuracy, distance_from_office, method, device_id, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session_id, v_uid, 'check_in', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, v_method, v_device_id, p_selfie_storage_path, v_risk_flags, p_idempotency_key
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

create or replace function public.check_out(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null,
  p_installation_id uuid default null,
  p_qr_token text default null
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
  v_device_id uuid;
  v_qr_res jsonb;
  v_method text := 'gps';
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

  if p_installation_id is not null then
    select id into v_device_id from public.device_registrations
    where employee_id = v_uid and installation_id = p_installation_id and revoked_at is null
    limit 1;
    if v_device_id is null then
      insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
      values (v_emp.company_id, v_uid, 'device_not_authorized', 'high', jsonb_build_object('installation_id', p_installation_id));
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DEVICE_NOT_AUTHORIZED', 'message', 'This device is not registered or has been revoked.'));
    end if;
    update public.device_registrations set last_seen_at = v_now where id = v_device_id;
  end if;

  if v_company.require_qr_attendance or coalesce(trim(p_qr_token), '') <> '' then
    if coalesce(trim(p_qr_token), '') = '' then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_REQUIRED', 'message', 'Dynamic QR scan is required for attendance.'));
    end if;
    v_qr_res := public.validate_qr(p_qr_token, 'check_out');
    if (v_qr_res->>'success')::boolean is not true then
      return v_qr_res;
    end if;
    v_method := 'qr_gps';
  end if;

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
    latitude, longitude, gps_accuracy, distance_from_office, method, device_id, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session.id, v_uid, 'check_out', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, v_method, v_device_id, p_selfie_storage_path, v_risk_flags, p_idempotency_key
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

revoke all on function public.register_device(uuid, text, text) from public;
revoke all on function public.revoke_device(uuid, text) from public;
revoke all on function public.generate_qr() from public;
revoke all on function public.validate_qr(text, text) from public;
revoke all on function public.check_in(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid, uuid, text) from public;
revoke all on function public.check_out(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid, uuid, text) from public;

grant execute on function public.register_device(uuid, text, text) to authenticated;
grant execute on function public.revoke_device(uuid, text) to authenticated;
grant execute on function public.generate_qr() to authenticated;
grant execute on function public.validate_qr(text, text) to authenticated;
grant execute on function public.check_in(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid, uuid, text) to authenticated;
grant execute on function public.check_out(uuid, double precision, double precision, double precision, timestamptz, text, boolean, uuid, uuid, text) to authenticated;
