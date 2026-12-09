-- Phase 1: Private RLS Helpers, Row Level Security Policies, and Trusted RPCs

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.current_user_company_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select company_id
  from public.profiles
  where id = (select auth.uid())
    and is_active = true
  limit 1;
$$;

create or replace function private.current_user_department_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select department_id
  from public.profiles
  where id = (select auth.uid())
    and is_active = true
  limit 1;
$$;

create or replace function private.current_user_role()
returns public.user_role
language sql
stable
security definer
set search_path = ''
as $$
  select role
  from public.profiles
  where id = (select auth.uid())
    and is_active = true
  limit 1;
$$;

create or replace function private.is_hr_or_super_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select role in ('super_admin', 'hr_admin')
     from public.profiles
     where id = (select auth.uid())
       and is_active = true
     limit 1),
    false
  );
$$;

revoke all on function private.current_user_company_id() from public;
revoke all on function private.current_user_department_id() from public;
revoke all on function private.current_user_role() from public;
revoke all on function private.is_hr_or_super_admin() from public;

grant execute on function private.current_user_company_id() to authenticated;
grant execute on function private.current_user_department_id() to authenticated;
grant execute on function private.current_user_role() to authenticated;
grant execute on function private.is_hr_or_super_admin() to authenticated;

-- Enable RLS on all core tables
alter table public.companies enable row level security;
alter table public.departments enable row level security;
alter table public.profiles enable row level security;
alter table public.device_registrations enable row level security;
alter table public.audit_logs enable row level security;

-- companies policies
create policy "companies_select_own"
  on public.companies for select
  to authenticated
  using (id = (select private.current_user_company_id()));

create policy "companies_update_admin"
  on public.companies for update
  to authenticated
  using (
    id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  )
  with check (
    id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  );

-- departments policies
create policy "departments_select_company"
  on public.departments for select
  to authenticated
  using (company_id = (select private.current_user_company_id()));

create policy "departments_insert_admin"
  on public.departments for insert
  to authenticated
  with check (
    company_id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  );

create policy "departments_update_admin"
  on public.departments for update
  to authenticated
  using (
    company_id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  )
  with check (
    company_id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  );

create policy "departments_delete_admin"
  on public.departments for delete
  to authenticated
  using (
    company_id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  );

-- profiles policies
create policy "profiles_select_scoped"
  on public.profiles for select
  to authenticated
  using (
    id = (select auth.uid())
    or (
      company_id = (select private.current_user_company_id())
      and (select private.is_hr_or_super_admin())
    )
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and department_id = (select private.current_user_department_id())
    )
  );

create policy "profiles_update_admin"
  on public.profiles for update
  to authenticated
  using (
    company_id = (select private.current_user_company_id())
    and (
      (select private.current_user_role()) = 'super_admin'
      or (
        (select private.current_user_role()) = 'hr_admin'
        and role <> 'super_admin'
      )
    )
  )
  with check (
    company_id = (select private.current_user_company_id())
    and (
      (select private.current_user_role()) = 'super_admin'
      or (
        (select private.current_user_role()) = 'hr_admin'
        and role <> 'super_admin'
      )
    )
  );

-- device_registrations policies
create policy "device_registrations_select_scoped"
  on public.device_registrations for select
  to authenticated
  using (
    employee_id = (select auth.uid())
    or (
      company_id = (select private.current_user_company_id())
      and (select private.is_hr_or_super_admin())
    )
  );

-- audit_logs policies
create policy "audit_logs_select_admin"
  on public.audit_logs for select
  to authenticated
  using (
    company_id = (select private.current_user_company_id())
    and (select private.is_hr_or_super_admin())
  );

-- Trusted RPCs
create or replace function public.get_my_profile()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_result jsonb;
begin
  if v_uid is null then
    return jsonb_build_object(
      'success', false,
      'data', null,
      'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.')
    );
  end if;

  select jsonb_build_object(
    'id', p.id,
    'company_id', p.company_id,
    'department_id', p.department_id,
    'employee_code', p.employee_code,
    'full_name', p.full_name,
    'email', p.email,
    'role', p.role,
    'is_active', p.is_active,
    'annual_leave_quota', p.annual_leave_quota,
    'department_name', d.name,
    'company_name', c.name,
    'company_timezone', c.timezone
  )
  into v_result
  from public.profiles p
  join public.companies c on c.id = p.company_id
  left join public.departments d on d.id = p.department_id
  where p.id = v_uid;

  if v_result is null then
    return jsonb_build_object(
      'success', false,
      'data', null,
      'error', jsonb_build_object('code', 'PROFILE_NOT_FOUND', 'message', 'Employee profile not found.')
    );
  end if;

  return jsonb_build_object(
    'success', true,
    'data', v_result,
    'error', null
  );
end;
$$;

create or replace function public.update_employee_role(
  p_employee_id uuid,
  p_new_role public.user_role,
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
  v_target public.profiles%rowtype;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions to update roles.'));
  end if;

  if p_employee_id = v_actor_id then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'INVALID_OPERATION', 'message', 'Cannot change your own role.'));
  end if;

  select * into v_target from public.profiles where id = p_employee_id and company_id = v_actor.company_id;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Employee not found.'));
  end if;

  if v_actor.role = 'hr_admin' and (v_target.role = 'super_admin' or p_new_role = 'super_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'HR Admin cannot modify or assign Super Admin role.'));
  end if;

  update public.profiles
  set role = p_new_role
  where id = p_employee_id;

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes, reason)
  values (
    v_actor.company_id,
    v_actor_id,
    'update_employee_role',
    'profiles',
    p_employee_id,
    jsonb_build_object('old_role', v_target.role, 'new_role', p_new_role),
    p_reason
  );

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', p_employee_id, 'role', p_new_role), 'error', null);
end;
$$;

create or replace function public.set_employee_active(
  p_employee_id uuid,
  p_is_active boolean,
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
  v_target public.profiles%rowtype;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions.'));
  end if;

  if p_employee_id = v_actor_id then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'INVALID_OPERATION', 'message', 'Cannot deactivate your own account.'));
  end if;

  select * into v_target from public.profiles where id = p_employee_id and company_id = v_actor.company_id;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Employee not found.'));
  end if;

  if v_actor.role = 'hr_admin' and v_target.role = 'super_admin' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'HR Admin cannot deactivate a Super Admin.'));
  end if;

  update public.profiles
  set is_active = p_is_active
  where id = p_employee_id;

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes, reason)
  values (
    v_actor.company_id,
    v_actor_id,
    'set_employee_active',
    'profiles',
    p_employee_id,
    jsonb_build_object('old_is_active', v_target.is_active, 'new_is_active', p_is_active),
    p_reason
  );

  return jsonb_build_object('success', true, 'data', jsonb_build_object('id', p_employee_id, 'is_active', p_is_active), 'error', null);
end;
$$;

revoke all on function public.get_my_profile() from public;
revoke all on function public.update_employee_role(uuid, public.user_role, text) from public;
revoke all on function public.set_employee_active(uuid, boolean, text) from public;

grant execute on function public.get_my_profile() to authenticated;
grant execute on function public.update_employee_role(uuid, public.user_role, text) to authenticated;
grant execute on function public.set_employee_active(uuid, boolean, text) to authenticated;
