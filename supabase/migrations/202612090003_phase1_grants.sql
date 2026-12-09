-- Phase 1: Grant table privileges to authenticated role (RLS policies enforce row-level access)

grant select, update on public.companies to authenticated;
grant select, insert, update, delete on public.departments to authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.device_registrations to authenticated;
grant select on public.audit_logs to authenticated;
