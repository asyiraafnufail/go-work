-- Phase 1 Dev Seed Data (Idempotent)
-- Default password for all Dev test accounts: Password123!

do $$
declare
  v_company_id uuid := '11111111-1111-1111-1111-111111111111';
  v_dept_eng uuid := '22222222-2222-2222-2222-222222222201';
  v_dept_ops uuid := '22222222-2222-2222-2222-222222222202';
  v_dept_hr  uuid := '22222222-2222-2222-2222-222222222203';

  v_users jsonb := '[
    {"id": "33333333-3333-3333-3333-333333333301", "email": "admin@gowork.dev",      "name": "Super Admin Dev", "code": "EMP-001", "role": "super_admin", "dept": "22222222-2222-2222-2222-222222222203"},
    {"id": "33333333-3333-3333-3333-333333333302", "email": "hr@gowork.dev",         "name": "HR Admin Dev",    "code": "EMP-002", "role": "hr_admin",    "dept": "22222222-2222-2222-2222-222222222203"},
    {"id": "33333333-3333-3333-3333-333333333303", "email": "supervisor@gowork.dev", "name": "Supervisor Dev",  "code": "EMP-003", "role": "supervisor",  "dept": "22222222-2222-2222-2222-222222222201"},
    {"id": "33333333-3333-3333-3333-333333333304", "email": "emp1@gowork.dev",       "name": "Employee One",    "code": "EMP-004", "role": "employee",    "dept": "22222222-2222-2222-2222-222222222201"},
    {"id": "33333333-3333-3333-3333-333333333305", "email": "emp2@gowork.dev",       "name": "Employee Two",    "code": "EMP-005", "role": "employee",    "dept": "22222222-2222-2222-2222-222222222202"}
  ]'::jsonb;
  v_item jsonb;
  v_uid uuid;
  v_email text;
  v_pw_hash text;
begin
  insert into public.companies (id, name, timezone, office_latitude, office_longitude, office_radius_meters, max_gps_accuracy_meters)
  values (v_company_id, 'Demo Company', 'Asia/Jakarta', -6.200000, 106.816666, 100, 50)
  on conflict (id) do nothing;

  insert into public.departments (id, company_id, name) values
    (v_dept_eng, v_company_id, 'Engineering'),
    (v_dept_ops, v_company_id, 'Operations'),
    (v_dept_hr,  v_company_id, 'Human Resources')
  on conflict (id) do nothing;

  v_pw_hash := extensions.crypt('Password123!', extensions.gen_salt('bf'));

  for v_item in select * from jsonb_array_elements(v_users)
  loop
    v_uid := (v_item->>'id')::uuid;
    v_email := v_item->>'email';

    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, recovery_sent_at, last_sign_in_at,
      raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    )
    values (
      '00000000-0000-0000-0000-000000000000',
      v_uid,
      'authenticated',
      'authenticated',
      v_email,
      v_pw_hash,
      now(),
      now(),
      now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      '{}'::jsonb,
      now(),
      now(),
      '', '', '', ''
    )
    on conflict (id) do nothing;

    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    )
    values (
      v_uid,
      v_uid,
      v_uid::text,
      jsonb_build_object('sub', v_uid::text, 'email', v_email, 'email_verified', true, 'phone_verified', false),
      'email',
      now(),
      now(),
      now()
    )
    on conflict (provider_id, provider) do nothing;

    insert into public.profiles (id, company_id, department_id, employee_code, full_name, email, role, is_active, annual_leave_quota)
    values (
      v_uid,
      v_company_id,
      (v_item->>'dept')::uuid,
      v_item->>'code',
      v_item->>'name',
      v_email,
      (v_item->>'role')::public.user_role,
      true,
      12
    )
    on conflict (id) do nothing;
  end loop;
end $$;

-- Phase 2: Default Shift Templates & Sample Today Shifts
do $$
declare
  v_company_id uuid := '11111111-1111-1111-1111-111111111111';
  v_tpl_morning uuid := '44444444-4444-4444-4444-444444444401';
  v_tpl_afternoon uuid := '44444444-4444-4444-4444-444444444402';
  v_tpl_night uuid := '44444444-4444-4444-4444-444444444403';
  v_today date := (now() at time zone 'Asia/Jakarta')::date;
begin
  insert into public.shift_templates (id, company_id, name, start_time, end_time, break_minutes, grace_minutes, early_checkin_minutes)
  values
    (v_tpl_morning,   v_company_id, 'Morning',   '07:00', '15:00', 60, 15, 60),
    (v_tpl_afternoon, v_company_id, 'Afternoon', '15:00', '23:00', 60, 15, 60),
    (v_tpl_night,     v_company_id, 'Night',     '23:00', '07:00', 60, 15, 60)
  on conflict (id) do nothing;

  insert into public.scheduled_shifts (company_id, employee_id, shift_template_id, work_date, starts_at, ends_at)
  select v_company_id, '33333333-3333-3333-3333-333333333304', v_tpl_morning, v_today,
         (v_today + time '07:00') at time zone 'Asia/Jakarta', (v_today + time '15:00') at time zone 'Asia/Jakarta'
  where not exists (
    select 1 from public.scheduled_shifts
    where employee_id = '33333333-3333-3333-3333-333333333304' and work_date = v_today and status <> 'cancelled'
  );

  insert into public.scheduled_shifts (company_id, employee_id, shift_template_id, work_date, starts_at, ends_at)
  select v_company_id, '33333333-3333-3333-3333-333333333305', v_tpl_night, v_today,
         (v_today + time '23:00') at time zone 'Asia/Jakarta', ((v_today + 1) + time '07:00') at time zone 'Asia/Jakarta'
  where not exists (
    select 1 from public.scheduled_shifts
    where employee_id = '33333333-3333-3333-3333-333333333305' and work_date = v_today and status <> 'cancelled'
  );
end $$;

-- Phase 4: Default Leave Types
insert into public.leave_types (id, company_id, name, requires_approval, default_annual_quota)
values
  ('55555555-5555-5555-5555-555555555501', '11111111-1111-1111-1111-111111111111', 'Annual Leave', true, 12),
  ('55555555-5555-5555-5555-555555555502', '11111111-1111-1111-1111-111111111111', 'Sick Leave', true, 12),
  ('55555555-5555-5555-5555-555555555503', '11111111-1111-1111-1111-111111111111', 'Personal Permission', true, 5)
on conflict (id) do nothing;
