-- Phase 2: Shift Management (shift_templates, holidays, scheduled_shifts, overlap trigger, RLS, RPCs)

create table public.shift_templates (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  start_time time not null,
  end_time time not null,
  is_overnight boolean generated always as (end_time <= start_time) stored,
  break_minutes integer not null default 60 check (break_minutes >= 0),
  grace_minutes integer not null default 15 check (grace_minutes >= 0),
  early_checkin_minutes integer not null default 60 check (early_checkin_minutes >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, name)
);

create index shift_templates_company_id_idx on public.shift_templates(company_id);

create table public.holidays (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  holiday_date date not null,
  name text not null,
  created_at timestamptz not null default now(),
  unique (company_id, holiday_date)
);

create index holidays_company_date_idx on public.holidays(company_id, holiday_date);

create table public.scheduled_shifts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  shift_template_id uuid not null references public.shift_templates(id) on delete restrict,
  work_date date not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'scheduled' check (status in ('scheduled', 'cancelled', 'completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);

create index scheduled_shifts_company_date_idx on public.scheduled_shifts(company_id, work_date);
create index scheduled_shifts_employee_date_idx on public.scheduled_shifts(employee_id, work_date);
create index scheduled_shifts_template_idx on public.scheduled_shifts(shift_template_id);

create trigger shift_templates_set_updated_at
  before update on public.shift_templates
  for each row execute function public.set_updated_at();

create trigger scheduled_shifts_set_updated_at
  before update on public.scheduled_shifts
  for each row execute function public.set_updated_at();

create or replace function public.prevent_overlapping_scheduled_shifts()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status <> 'cancelled' then
    if exists (
      select 1
      from public.scheduled_shifts s
      where s.employee_id = new.employee_id
        and s.id <> new.id
        and s.status <> 'cancelled'
        and tstzrange(s.starts_at, s.ends_at, '[)') && tstzrange(new.starts_at, new.ends_at, '[)')
    ) then
      raise exception 'OVERLAPPING_SHIFT';
    end if;
  end if;
  return new;
end;
$$;

create trigger scheduled_shifts_prevent_overlap
  before insert or update on public.scheduled_shifts
  for each row execute function public.prevent_overlapping_scheduled_shifts();

-- RLS & Grants
alter table public.shift_templates enable row level security;
alter table public.holidays enable row level security;
alter table public.scheduled_shifts enable row level security;

grant select, insert, update, delete on public.shift_templates to authenticated;
grant select, insert, update, delete on public.holidays to authenticated;
grant select, insert, update, delete on public.scheduled_shifts to authenticated;

create policy "shift_templates_select_company"
  on public.shift_templates for select to authenticated
  using (company_id = (select private.current_user_company_id()));

create policy "shift_templates_write_admin"
  on public.shift_templates for all to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
  with check (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

create policy "holidays_select_company"
  on public.holidays for select to authenticated
  using (company_id = (select private.current_user_company_id()));

create policy "holidays_write_admin"
  on public.holidays for all to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
  with check (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

create policy "scheduled_shifts_select_scoped"
  on public.scheduled_shifts for select to authenticated
  using (
    employee_id = (select auth.uid())
    or (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
    or (
      company_id = (select private.current_user_company_id())
      and (select private.current_user_role()) = 'supervisor'
      and exists (
        select 1 from public.profiles p
        where p.id = scheduled_shifts.employee_id
          and p.department_id = (select private.current_user_department_id())
      )
    )
  );

create policy "scheduled_shifts_write_admin"
  on public.scheduled_shifts for all to authenticated
  using (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()))
  with check (company_id = (select private.current_user_company_id()) and (select private.is_hr_or_super_admin()));

-- Trusted RPCs
create or replace function public.assign_shift(
  p_employee_id uuid,
  p_shift_template_id uuid,
  p_work_date date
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
  v_tpl public.shift_templates%rowtype;
  v_tz text;
  v_starts_at timestamptz;
  v_ends_at timestamptz;
  v_shift_id uuid;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions to assign shifts.'));
  end if;

  select * into v_emp from public.profiles where id = p_employee_id and company_id = v_actor.company_id and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Active employee not found.'));
  end if;

  select * into v_tpl from public.shift_templates where id = p_shift_template_id and company_id = v_actor.company_id and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NOT_FOUND', 'message', 'Active shift template not found.'));
  end if;

  select timezone into v_tz from public.companies where id = v_actor.company_id;
  v_starts_at := ((p_work_date + v_tpl.start_time) at time zone v_tz);
  v_ends_at := (((p_work_date + case when v_tpl.is_overnight then 1 else 0 end) + v_tpl.end_time) at time zone v_tz);

  begin
    insert into public.scheduled_shifts (company_id, employee_id, shift_template_id, work_date, starts_at, ends_at)
    values (v_actor.company_id, p_employee_id, p_shift_template_id, p_work_date, v_starts_at, v_ends_at)
    returning id into v_shift_id;
  exception when others then
    if sqlerrm like '%OVERLAPPING_SHIFT%' then
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OVERLAPPING_SHIFT', 'message', 'Employee already has an overlapping shift.'));
    end if;
    raise;
  end;

  insert into public.audit_logs (company_id, actor_id, action, table_name, record_id, changes)
  values (
    v_actor.company_id,
    v_actor_id,
    'assign_shift',
    'scheduled_shifts',
    v_shift_id,
    jsonb_build_object('employee_id', p_employee_id, 'shift_template_id', p_shift_template_id, 'work_date', p_work_date)
  );

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object('id', v_shift_id, 'starts_at', v_starts_at, 'ends_at', v_ends_at),
    'error', null
  );
end;
$$;

create or replace function public.get_my_schedule(
  p_from date default current_date,
  p_to date default current_date + 7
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
      'id', s.id,
      'work_date', s.work_date,
      'starts_at', s.starts_at,
      'ends_at', s.ends_at,
      'status', s.status,
      'shift_name', t.name,
      'start_time', t.start_time,
      'end_time', t.end_time,
      'is_overnight', t.is_overnight,
      'grace_minutes', t.grace_minutes,
      'early_checkin_minutes', t.early_checkin_minutes
    ) order by s.starts_at asc
  ), '[]'::jsonb)
  into v_rows
  from public.scheduled_shifts s
  join public.shift_templates t on t.id = s.shift_template_id
  where s.employee_id = v_uid
    and s.work_date between p_from and p_to
    and s.status <> 'cancelled';

  return jsonb_build_object('success', true, 'data', v_rows, 'error', null);
end;
$$;

revoke all on function public.assign_shift(uuid, uuid, date) from public;
revoke all on function public.get_my_schedule(date, date) from public;
grant execute on function public.assign_shift(uuid, uuid, date) to authenticated;
grant execute on function public.get_my_schedule(date, date) to authenticated;
