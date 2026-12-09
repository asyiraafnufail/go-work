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
