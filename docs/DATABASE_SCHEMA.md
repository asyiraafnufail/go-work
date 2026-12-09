# Database Schema

- **Core**: `companies`, `departments`, `profiles`, `device_registrations`
- **Shifts**: `shift_templates`, `scheduled_shifts`
- **Attendance**: `attendance_sessions`, `attendance_events` (immutable, includes `selfie_storage_path`)
- **HR**: `leave_types` (with `default_annual_quota`), `leave_requests`, `overtime_requests`, `approval_logs`
- **Security & Audit**: `qr_challenges`, `qr_challenge_uses`, `security_events`, `audit_logs`

Migrations will be added incrementally starting in Phase 1 under `supabase/migrations/`.
