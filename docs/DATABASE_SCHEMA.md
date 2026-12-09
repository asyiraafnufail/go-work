# Database Schema

All schema changes are tracked in `supabase/migrations/`:
1. `202612090001_phase1_core_tables.sql` — `companies`, `departments`, `profiles`, `device_registrations`, `audit_logs`
2. `202612090002_phase1_rls_and_rpcs.sql` — `private.*` helpers, RLS policies, `get_my_profile`, `update_employee_role`, `set_employee_active`
3. `202612090003_phase1_grants.sql` — explicit table `GRANT`s for `authenticated`
4. `202612090004_phase2_shifts.sql` — `shift_templates`, `holidays`, `scheduled_shifts`, overlap trigger, `assign_shift`, `get_my_schedule`
5. `202612090005_phase3_attendance.sql` — `attendance_sessions`, `attendance_events`, `security_events`, `attendance-selfies` private bucket, `check_in`, `check_out`, `get_my_attendance`, `get_attendance_detail`
6. `202612090006_phase4_hr.sql` — `leave_types`, `leave_requests`, `overtime_requests`, `approval_logs`, `submit_leave_request`, `submit_overtime_request`, `approve_request`, `reject_request`, `correct_attendance`
7. `202612090007_phase5_security.sql` — `qr_challenges`, `qr_challenge_uses`, `register_device`, `revoke_device`, `generate_qr`, `validate_qr`
8. `202612090008_phase5_hardening.sql` — QR validation order fix, `profiles` grant tightening, `cleanup_expired_selfies`
9. `202612090009_phase6_reporting.sql` — `get_attendance_report`, `get_monthly_employee_summary`
