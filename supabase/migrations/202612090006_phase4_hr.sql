-- Phase 4: HR Management (leave_types, leave_requests, overtime_requests, approval_logs, RPCs)

create table public.leave_types (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  requires_approval boolean not null default true,
  default_annual_quota integer not null default 12 check (default_annual_quota >= 0),
  created_at timestamptz not null default now(),
  unique (company_id, name)
);

create index leave_types_company_idx on public.leave_types(company_id);

create table public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  leave_type_id uuid not null references public.leave_types(id) on delete restrict,
  start_date date not null,
  end_date date not null check (end_date >= start_date),
  reason text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  approved_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index leave_requests_company_idx on public.leave_requests(company_id, created_at desc);
create index leave_requests_employee_idx on public.leave_requests(employee_id, created_at desc);

create trigger leave_requests_set_updated_at
  before update on public.leave_requests
  for each row execute function public.set_updated_at();

create table public.overtime_requests (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  scheduled_shift_id uuid references public.scheduled_shifts(id) on delete set null,
  start_at timestamptz not null,
  end_at timestamptz not null check (end_at > start_at),
  reason text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  approved_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index overtime_requests_company_idx on public.overtime_requests(company_id, created_at desc);
create index overtime_requests_employee_idx on public.overtime_requests(employee_id, created_at desc);

create trigger overtime_requests_set_updated_at
  before update on public.overtime_requests
  for each row execute function public.set_updated_at();

create table public.approval_logs (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  request_type text not null check (request_type in ('leave', 'overtime')),
  request_id uuid not null,
  approver_id uuid references public.profiles(id) on delete set null,
  action text not null check (action in ('approved', 'rejected')),
  notes text,
  created_at timestamptz not null default now()
);

create index approval_logs_company_idx on public.approval_logs(company_id, created_at desc);

-- RLS & Grants
alter table public.leave_types enable row level security;
alter table public.leave_requests enable row level security;
alter table public.overtime_requests enable row level security;
alter table public.approval_logs enable row level security;

grant select, insert, update, delete on public.leave_types to authenticated;
grant select on public.leave_requests to authenticated;
grant select on public.overtime_requests to authenticated;
grant select on public.approval_logs to authenticated;

create policy "leave_types_select_company"
  on public.leave_types for select to authenticated
  using (company_id = (select private.current_user_company_id()));

create policy "leave_types_write_admin"
  on public.leave_types for all to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
  with check (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

create policy "leave_requests_select_scoped"
  on public.leave_requests for select to authenticated
  using (
    employee_id = (select auth.uid())
    or (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and exists (
        select 1 from public.profiles p
        where p.id = leave_requests.employee_id
          and p.department_id = (select private.current_user_department_id())
      )
    )
  );

create policy "overtime_requests_select_scoped"
  on public.overtime_requests for select to authenticated
  using (
    employee_id = (select auth.uid())
    or (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and exists (
        select 1 from public.profiles p
        where p.id = overtime_requests.employee_id
          and p.department_id = (select private.current_user_department_id())
      )
    )
  );

create policy "approval_logs_select_scoped"
  on public.approval_logs for select to authenticated
  using (
    company_id = (select private.current_user_company_id())
    and (
      (select private.is_hr_or_super_admin())
      or (select private.current_user_role()) = 'supervisor'
    )
  );

-- Trusted RPCs
create or replace function public.submit_leave_request(
  p_leave_type_id uuid,
  p_start_date date,
  p_end_date date,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_emp public.profiles%rowtype;
  v_lt public.leave_types%rowtype;
  v_id uuid;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee not found.'));
  end if;

  select * into v_lt from public.leave_types where id = p_leave_type_id and company_id = v_emp.company_id;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Leave type not found.'));
  end if;

  if p_end_date < p_start_date then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'End date must be on or after start date.'));
  end if;

  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Reason is required.'));
  end if;

  insert into public.leave_requests (company_id, employee_id, leave_type_id, start_date, end_date, reason)
  values (v_emp.company_id, v_uid, p_leave_type_id, p_start_date, p_end_date, trim(p_reason))
  returning id into v_id;

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', v_id), 'error', null);
end;
$$;

create or replace function public.submit_overtime_request(
  p_scheduled_shift_id uuid,
  p_start_at timestamptz,
  p_end_at timestamptz,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_emp public.profiles%rowtype;
  v_id uuid;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee not found.'));
  end if;

  if p_end_at <= p_start_at then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'End time must be after start time.'));
  end if;

  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Reason is required.'));
  end if;

  insert into public.overtime_requests (company_id, employee_id, scheduled_shift_id, start_at, end_at, reason)
  values (v_emp.company_id, v_uid, p_scheduled_shift_id, p_start_at, p_end_at, trim(p_reason))
  returning id into v_id;

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', v_id), 'error', null);
end;
$$;

create or replace function public._process_hr_request(
  p_request_type text,
  p_request_id uuid,
  p_action text,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := (select auth.uid());
  v_actor public.profiles%rowtype;
  v_emp public.profiles%rowtype;
  v_leave public.leave_requests%rowtype;
  v_ot public.overtime_requests%rowtype;
  v_ot_minutes integer;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin', 'supervisor') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions to process requests.'));
  end if;

  if p_request_type = 'leave' then
    select * into v_leave from public.leave_requests where id = p_request_id and company_id = v_actor.company_id;
    if not found then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Leave request not found.'));
    end if;
    if v_leave.status <> 'pending' then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'ALREADY_PROCESSED', 'message', 'Request has already been processed.'));
    end if;
    if v_leave.employee_id = v_actor_id then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Cannot approve or reject your own request.'));
    end if;

    select * into v_emp from public.profiles where id = v_leave.employee_id;
    if v_actor.role = 'supervisor' and v_emp.department_id is distinct from v_actor.department_id then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Supervisors can only process requests in their own department.'));
    end if;

    update public.leave_requests set status = p_action, approved_by = v_actor_id where id = p_request_id;
  elsif p_request_type = 'overtime' then
    select * into v_ot from public.overtime_requests where id = p_request_id and company_id = v_actor.company_id;
    if not found then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Overtime request not found.'));
    end if;
    if v_ot.status <> 'pending' then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'ALREADY_PROCESSED', 'message', 'Request has already been processed.'));
    end if;
    if v_ot.employee_id = v_actor_id then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Cannot approve or reject your own request.'));
    end if;

    select * into v_emp from public.profiles where id = v_ot.employee_id;
    if v_actor.role = 'supervisor' and v_emp.department_id is distinct from v_actor.department_id then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Supervisors can only process requests in their own department.'));
    end if;

    update public.overtime_requests set status = p_action, approved_by = v_actor_id where id = p_request_id;

    if p_action = 'approved' and v_ot.scheduled_shift_id is not null then
      v_ot_minutes := floor(extract(epoch from (v_ot.end_at - v_ot.start_at)) / 60)::integer;
      update public.attendance_sessions
      set overtime_minutes = overtime_minutes + v_ot_minutes
      where scheduled_shift_id = v_ot.scheduled_shift_id;
    end if;
  else
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Invalid request type.'));
  end if;

  insert into public.approval_logs (company_id, request_type, request_id, approver_id, action, notes)
  values (v_actor.company_id, p_request_type, p_request_id, v_actor_id, p_action, p_notes);

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes, reason)
  values (
    v_actor.company_id, v_actor_id, p_action || '_' || p_request_type,
    case when p_request_type = 'leave' then 'leave_requests' else 'overtime_requests' end,
    p_request_id, jsonb_build_object('status', p_action), p_notes
  );

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', p_request_id, 'status', p_action), 'error', null);
end;
$$;

create or replace function public.approve_request(
  p_request_type text,
  p_request_id uuid,
  p_notes text default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public._process_hr_request(p_request_type, p_request_id, 'approved', p_notes);
$$;

create or replace function public.reject_request(
  p_request_type text,
  p_request_id uuid,
  p_notes text default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public._process_hr_request(p_request_type, p_request_id, 'rejected', p_notes);
$$;

create or replace function public.correct_attendance(
  p_session_id uuid,
  p_check_in_at timestamptz,
  p_check_out_at timestamptz,
  p_status public.attendance_status,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := (select auth.uid());
  v_actor public.profiles%rowtype;
  v_session public.attendance_sessions%rowtype;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Only HR Admin or Super Admin can correct attendance.'));
  end if;

  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'VALIDATION_ERROR', 'message', 'Correction reason is required.'));
  end if;

  select * into v_session from public.attendance_sessions where id = p_session_id and company_id = v_actor.company_id;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Attendance session not found.'));
  end if;

  update public.attendance_sessions
  set
    check_in_at = coalesce(p_check_in_at, check_in_at),
    check_out_at = p_check_out_at,
    status = p_status,
    needs_review = false
  where id = p_session_id;

  insert into public.attendance_events (
    company_id, attendance_session_id, employee_id, event_type, recorded_at, method, notes
  )
  values (
    v_actor.company_id, p_session_id, v_session.employee_id, 'admin_correction', now(), 'admin', trim(p_reason)
  );

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes, reason)
  values (
    v_actor.company_id, v_actor_id, 'correct_attendance', 'attendance_sessions', p_session_id,
    jsonb_build_object('old_status', v_session.status, 'new_status', p_status, 'check_in_at', p_check_in_at, 'check_out_at', p_check_out_at),
    trim(p_reason)
  );

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', p_session_id, 'status', p_status), 'error', null);
end;
$$;

revoke all on function public.submit_leave_request(uuid, date, date, text) from public;
revoke all on function public.submit_overtime_request(uuid, timestamptz, timestamptz, text) from public;
revoke all on function public._process_hr_request(text, uuid, text, text) from public;
revoke all on function public.approve_request(text, uuid, text) from public;
revoke all on function public.reject_request(text, uuid, text) from public;
revoke all on function public.correct_attendance(uuid, timestamptz, timestamptz, public.attendance_status, text) from public;

grant execute on function public.submit_leave_request(uuid, date, date, text) to authenticated;
grant execute on function public.submit_overtime_request(uuid, timestamptz, timestamptz, text) to authenticated;
grant execute on function public.approve_request(text, uuid, text) to authenticated;
grant execute on function public.reject_request(text, uuid, text) to authenticated;
grant execute on function public.correct_attendance(uuid, timestamptz, timestamptz, public.attendance_status, text) to authenticated;
