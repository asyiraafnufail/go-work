-- Phase 6: Reporting RPCs (Timezone-aware Attendance Report & Monthly Employee Summary)

create or replace function public.get_attendance_report(
  p_from date,
  p_to date,
  p_employee_id uuid default null
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_tz text := 'Asia/Jakarta';
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select c.timezone into v_tz
  from public.profiles p
  join public.companies c on c.id = p.company_id
  where p.id = v_uid
  limit 1;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'shift_id', s.id,
      'work_date', s.work_date,
      'employee_id', p.id,
      'employee_code', p.employee_code,
      'full_name', p.full_name,
      'department_name', coalesce(d.name, '-'),
      'shift_name', t.name,
      'check_in_local', case when a.check_in_at is not null then to_char(a.check_in_at at time zone c.timezone, 'YYYY-MM-DD HH24:MI:SS') else null end,
      'check_out_local', case when a.check_out_at is not null then to_char(a.check_out_at at time zone c.timezone, 'YYYY-MM-DD HH24:MI:SS') else null end,
      'late_minutes', coalesce(a.late_minutes, 0),
      'early_leave_minutes', coalesce(a.early_leave_minutes, 0),
      'overtime_minutes', coalesce(a.overtime_minutes, 0),
      'effective_status', case
        when a.id is not null then a.status::text
        when exists (
          select 1 from public.leave_requests lr
          where lr.employee_id = s.employee_id
            and lr.status = 'approved'
            and s.work_date between lr.start_date and lr.end_date
        ) then 'on_leave'
        when s.ends_at < now() then 'absent'
        else 'scheduled'
      end
    ) order by s.work_date desc, p.employee_code asc
  ), '[]'::jsonb)
  into v_rows
  from public.scheduled_shifts s
  join public.profiles p on p.id = s.employee_id
  join public.companies c on c.id = s.company_id
  join public.shift_templates t on t.id = s.shift_template_id
  left join public.departments d on d.id = p.department_id
  left join public.attendance_sessions a on a.scheduled_shift_id = s.id
  where s.work_date between p_from and p_to
    and s.status <> 'cancelled'
    and (p_employee_id is null or s.employee_id = p_employee_id);

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object('timezone', coalesce(v_tz, 'Asia/Jakarta'), 'rows', v_rows),
    'error', null
  );
end;
$$;

create or replace function public.get_monthly_employee_summary(
  p_year integer,
  p_month integer
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_from date := make_date(p_year, p_month, 1);
  v_to date := (make_date(p_year, p_month, 1) + interval '1 month - 1 day')::date;
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  with base as (
    select
      p.id as employee_id,
      p.employee_code,
      p.full_name,
      coalesce(d.name, '-') as department_name,
      s.id as shift_id,
      coalesce(a.late_minutes, 0) as late_minutes,
      coalesce(a.early_leave_minutes, 0) as early_leave_minutes,
      coalesce(a.overtime_minutes, 0) as overtime_minutes,
      case
        when a.id is not null then a.status::text
        when exists (
          select 1 from public.leave_requests lr
          where lr.employee_id = s.employee_id
            and lr.status = 'approved'
            and s.work_date between lr.start_date and lr.end_date
        ) then 'on_leave'
        when s.ends_at < now() then 'absent'
        else 'scheduled'
      end as eff_status
    from public.profiles p
    left join public.departments d on d.id = p.department_id
    left join public.scheduled_shifts s
      on s.employee_id = p.id
      and s.work_date between v_from and v_to
      and s.status <> 'cancelled'
    left join public.attendance_sessions a on a.scheduled_shift_id = s.id
    where p.is_active = true
  ),
  grouped as (
    select
      employee_id,
      employee_code,
      full_name,
      department_name,
      count(shift_id)::integer as total_shifts,
      count(*) filter (where eff_status = 'present')::integer as present_days,
      count(*) filter (where eff_status = 'late')::integer as late_days,
      count(*) filter (where eff_status = 'absent')::integer as absent_days,
      count(*) filter (where eff_status = 'on_leave')::integer as on_leave_days,
      count(*) filter (where eff_status = 'needs_review')::integer as needs_review_days,
      coalesce(sum(late_minutes), 0)::integer as total_late_minutes,
      coalesce(sum(early_leave_minutes), 0)::integer as total_early_leave_minutes,
      coalesce(sum(overtime_minutes), 0)::integer as total_overtime_minutes
    from base
    group by employee_id, employee_code, full_name, department_name
  )
  select coalesce(jsonb_agg(to_jsonb(g.*) order by g.employee_code asc), '[]'::jsonb)
  into v_rows
  from grouped g;

  return jsonb_build_object('success', true, 'data', v_rows, 'error', null);
end;
$$;

revoke all on function public.get_attendance_report(date, date, uuid) from public;
revoke all on function public.get_monthly_employee_summary(integer, integer) from public;
grant execute on function public.get_attendance_report(date, date, uuid) to authenticated;
grant execute on function public.get_monthly_employee_summary(integer, integer) to authenticated;
