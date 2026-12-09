-- Phase 1: Core Tables (companies, departments, profiles, device_registrations, audit_logs)

create type public.user_role as enum (
  'super_admin',
  'hr_admin',
  'supervisor',
  'employee'
);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  timezone text not null default 'Asia/Jakarta',
  office_latitude double precision not null check (office_latitude between -90 and 90),
  office_longitude double precision not null check (office_longitude between -180 and 180),
  office_radius_meters integer not null default 100 check (office_radius_meters between 10 and 5000),
  max_gps_accuracy_meters integer not null default 50 check (max_gps_accuracy_meters between 5 and 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.departments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, name)
);

create index departments_company_id_idx on public.departments(company_id);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete restrict,
  department_id uuid references public.departments(id) on delete set null,
  employee_code text not null,
  full_name text not null,
  email text not null,
  role public.user_role not null default 'employee',
  is_active boolean not null default true,
  annual_leave_quota integer not null default 12 check (annual_leave_quota >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, employee_code)
);

create index profiles_company_id_idx on public.profiles(company_id);
create index profiles_department_id_idx on public.profiles(department_id);
create index profiles_company_role_idx on public.profiles(company_id, role);

create table public.device_registrations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  employee_id uuid not null references public.profiles(id) on delete cascade,
  installation_id uuid not null,
  platform text not null check (platform in ('android', 'ios')),
  device_name text not null,
  registered_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);

create unique index device_registrations_one_active_per_employee
  on public.device_registrations(employee_id)
  where revoked_at is null;

create index device_registrations_company_id_idx on public.device_registrations(company_id);
create index device_registrations_employee_id_idx on public.device_registrations(employee_id);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  table_name text not null,
  record_id uuid,
  changes jsonb not null default '{}'::jsonb,
  reason text,
  created_at timestamptz not null default now()
);

create index audit_logs_company_created_idx on public.audit_logs(company_id, created_at desc);
create index audit_logs_actor_id_idx on public.audit_logs(actor_id);

create trigger companies_set_updated_at
  before update on public.companies
  for each row execute function public.set_updated_at();

create trigger departments_set_updated_at
  before update on public.departments
  for each row execute function public.set_updated_at();

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();
