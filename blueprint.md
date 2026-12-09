# PROJECT EXECUTION BLUEPRINT
## Employee Attendance & HR Management System

**Document Version:** 1.1  
**Project Status:** Implemented (Phases 0–6 + UI Modernization + Security Hardening)  
**Target Infrastructure Cost:** Rp0/month (Free Tier)  
**Target Organization:** Single-office company  
**Target Employees:** 1–10 employees  
**Platforms:** Android, iOS, Web Admin

---

# 1. PROJECT OVERVIEW

## 1.1 Project Vision

Membangun aplikasi Employee Attendance & HR Management System yang menyediakan sistem absensi karyawan, pengelolaan HR sederhana, dan mekanisme keamanan untuk mengurangi manipulasi kehadiran.

Sistem terdiri dari tiga bagian utama:

1. Employee Mobile Application.
2. HR/Admin Web Dashboard.
3. Backend & Database Infrastructure.

Aplikasi mobile digunakan oleh karyawan melalui perangkat pribadi (BYOD). Dashboard web digunakan oleh HR dan administrator.

## 1.2 Product Objectives

- Mempermudah proses check-in dan check-out.
- Memvalidasi kehadiran berdasarkan lokasi kantor.
- Mendukung tiga jenis shift: pagi, siang, dan malam.
- Menyediakan riwayat dan laporan kehadiran.
- Mengelola cuti, izin, dan lembur.
- Mengurangi risiko titip absen dan manipulasi lokasi.
- Menyediakan audit trail untuk aktivitas penting.
- Mendukung Android dan iOS.
- Menjaga biaya infrastruktur seminimal mungkin dengan target Rp0.

## 1.3 Product Scope

Produk memiliki tiga pilar utama.

### A. Attendance Management

- GPS attendance.
- Office geofencing.
- Check-in / check-out.
- Attendance history.
- Shift scheduling.
- Late attendance detection.
- Early departure detection.
- Overtime calculation.
- Dynamic QR attendance (security enhancement).

### B. HR Management

- Employee management.
- Department management.
- Shift management.
- Leave management.
- Permission requests.
- Overtime requests.
- Approval workflow.
- Employee attendance reports.

### C. Attendance Security

- Device registration.
- Device binding.
- GPS anomaly detection.
- Mock location signals.
- App integrity verification.
- Dynamic QR validation.
- Duplicate attendance prevention.
- Audit logs.
- Security events.
- Risk-based review.

---

# 2. SYSTEM REQUIREMENTS

## 2.1 User Roles

Implementasi RBAC (Role-Based Access Control).

| Role | Permissions |
|---|---|
| Super Admin | Full system access |
| HR Admin | Employee, attendance, schedules, HR |
| Supervisor | View team attendance and approve assigned requests |
| Employee | Personal attendance, profile, leave and overtime requests |

Permissions must be enforced on the backend, not only hidden in the frontend.

## 2.2 Employee Mobile Application

Required screens:

1. Splash Screen.
2. Login.
3. Dashboard.
4. Check-in.
5. Check-out.
6. Attendance History.
7. Attendance Detail.
8. Work Schedule.
9. Leave Request.
10. Overtime Request.
11. Request History.
12. Employee Profile (with Change Password).
13. Device Registration.
14. Forgot Password (Login bottom sheet).
15. Branded App Icon (`Go-Work`), Native Splash Screen, & Floating Pill UI (TopBar, BottomAppBar + Center FAB, Toast with GPS/Device action shortcuts).

### Dashboard Requirements

Display:

- Employee name.
- Employee ID.
- Current date.
- Assigned shift.
- Shift start and end.
- Today's attendance status.
- Check-in timestamp.
- Check-out timestamp.
- Current location validation status.
- Attendance action button.
- Monthly attendance summary.

### Attendance UX

Employee flow:

1. Open application.
2. Authenticate if necessary.
3. View today's schedule.
4. Press Check-in.
5. Request foreground location permission if not already granted.
6. Capture current GPS coordinates and accuracy.
7. Submit attendance request.
8. Backend validates attendance.
9. Display transaction result.

Check-out follows the same process.

Do not continuously track employee location in the background.

## 2.3 Admin Dashboard

Required modules:

### Dashboard
- Total employees.
- Present today.
- Late employees.
- Absent employees.
- Employees currently on leave.
- Attendance summary.

### Employee Management
- Create employee.
- Edit employee.
- Deactivate employee.
- Assign department.
- Assign role.
- Register employee account.

### Shift Management
- Create shift template.
- Edit shift.
- Activate/deactivate shift.
- Assign shift to employees (single & bulk weekly generator).

### Attendance Management
- View daily attendance.
- View monthly attendance.
- View employee attendance.
- Review suspicious attendance.
- Correct attendance with mandatory reason.
- Export reports.

### HR Management
- Leave requests.
- Permission requests.
- Overtime requests.
- Approval and rejection.
- Approval history.

### Security Dashboard
- Registered devices.
- New device alerts.
- GPS anomalies.
- Integrity verification failures.
- QR replay attempts.
- Security event history.
- Audit Logs viewer (`/audit-logs`).

### Office Settings & Auth
- Interactive Office Location Map Picker (OpenStreetMap + Leaflet + Nominatim search + live geofence radius).
- Password reset landing page (`/reset-password`).

---

# 3. TECHNOLOGY STACK

Use stable, maintained versions of dependencies. Pin versions and commit lockfiles. Do not blindly upgrade dependencies during feature development.

| Layer | Technology |
|---|---|
| Mobile | Flutter / Dart (`flutter_riverpod`, `go_router`, `supabase_flutter`) |
| Admin Web | React + TypeScript + Vite (`tailwindcss`, `react-router-dom`, `@tanstack/react-query`, `lucide-react`) |
| Backend | Supabase |
| Database | PostgreSQL |
| Authentication | Supabase Auth |
| Server Logic | PostgreSQL RPC + Edge Functions |
| Authorization | PostgreSQL RLS |
| QR Scanner | `mobile_scanner` (Flutter) |
| GPS | `geolocator` (Flutter) |
| Maps | Leaflet + OpenStreetMap + Nominatim (Admin Web, Rp0) |
| Branding & Splash | `flutter_launcher_icons` + `flutter_native_splash` |
| Version Control | Git / GitHub + GitHub Actions (iOS sideload `.ipa` & Android `.apk`) |
| Local Development | Supabase CLI + Supabase Cloud Dev project (no Docker required) |
| Admin Hosting | Free static hosting |
| Backend Hosting | Supabase Free |

## 3.1 Infrastructure Principles

- Prefer free and open-source tools.
- Avoid paid APIs unless explicitly approved.
- Avoid unnecessary third-party dependencies.
- Avoid microservices.
- Use one modular backend.
- Keep sensitive logic server-side.
- Maintain portability of database and business logic.
- Never depend on a free-tier feature without checking its current limitations.

## 3.2 Cost Constraints

Target operational infrastructure cost: Rp0/month.

Use available free tiers for database, authentication, hosting, and source control.

Important restrictions:

- Supabase Free may pause inactive projects.
- Free tiers have storage, bandwidth, compute, and invocation limits.
- Free-tier backup guarantees must not be assumed.
- iOS Personal Team provisioning has limitations and short validity.
- Public iOS distribution may require a paid Apple Developer Program.
- No paid map API, SMS, email, or push-notification service may be introduced without approval.

Implement local database backup and restoration procedures.

---

# 4. REPOSITORY STRUCTURE

Use a monorepo directly at the workspace root (`go-work/`).

```text
go-work/
│
├── apps/
│   ├── mobile/
│   │   ├── lib/
│   │   │   ├── core/
│   │   │   ├── config/
│   │   │   ├── models/
│   │   │   ├── services/
│   │   │   ├── repositories/
│   │   │   ├── features/
│   │   │   │   ├── auth/
│   │   │   │   ├── dashboard/
│   │   │   │   ├── attendance/
│   │   │   │   ├── schedule/
│   │   │   │   ├── leave/
│   │   │   │   ├── overtime/
│   │   │   │   └── profile/
│   │   │   └── main.dart
│   │   ├── test/
│   │   └── pubspec.yaml
│   │
│   └── admin/
│       ├── src/
│       │   ├── components/
│       │   ├── layouts/
│       │   ├── pages/
│       │   ├── features/
│       │   ├── services/
│       │   ├── hooks/
│       │   ├── types/
│       │   └── main.tsx
│       └── package.json
│
├── supabase/
│   ├── migrations/
│   ├── functions/
│   ├── seed.sql
│   └── config.toml
│
├── docs/
│   ├── PRODUCT_REQUIREMENTS.md
│   ├── ARCHITECTURE.md
│   ├── DATABASE_SCHEMA.md
│   ├── SECURITY.md
│   ├── API_SPECIFICATION.md
│   ├── TESTING.md
│   └── DEPLOYMENT.md
│
├── scripts/
├── .env.example
├── .gitignore
└── README.md
```

Maintain separation between UI, domain logic, data access, and infrastructure.

Do not put database queries directly inside UI components.

---

# 5. DATABASE ARCHITECTURE

Use PostgreSQL with UUID primary keys.

All timestamps must use TIMESTAMPTZ.

Company timezone defaults to `Asia/Jakarta`.

Store timestamps in UTC and render them using the configured company timezone.

## 5.1 Core Tables

### companies

Purpose: Company identity and office configuration.

Columns:

- id UUID PRIMARY KEY
- name TEXT NOT NULL
- timezone TEXT NOT NULL DEFAULT 'Asia/Jakarta'
- office_latitude DOUBLE PRECISION
- office_longitude DOUBLE PRECISION
- office_radius_meters INTEGER DEFAULT 100
- max_gps_accuracy_meters INTEGER DEFAULT 50
- created_at TIMESTAMPTZ

### departments

- id UUID PRIMARY KEY
- company_id UUID REFERENCES companies
- name TEXT NOT NULL
- created_at TIMESTAMPTZ

Unique constraint: company_id + name.

### profiles

Connect Supabase Auth users with employee profiles.

- id UUID PRIMARY KEY REFERENCES auth.users
- company_id UUID REFERENCES companies
- department_id UUID REFERENCES departments
- employee_code TEXT NOT NULL
- full_name TEXT NOT NULL
- role ENUM
- is_active BOOLEAN DEFAULT TRUE
- created_at TIMESTAMPTZ

Roles:

- super_admin
- hr_admin
- supervisor
- employee

Employee records must be unique within a company.

### device_registrations

- id UUID PRIMARY KEY
- employee_id UUID REFERENCES profiles
- installation_id UUID
- platform TEXT
- device_name TEXT
- registered_at TIMESTAMPTZ
- last_seen_at TIMESTAMPTZ
- revoked_at TIMESTAMPTZ

Do not collect IMEI or unnecessary hardware identifiers.

## 5.2 Shift Tables

### shift_templates

- id UUID PRIMARY KEY
- company_id UUID
- name TEXT
- start_time TIME
- end_time TIME
- break_minutes INTEGER
- grace_minutes INTEGER
- early_checkin_minutes INTEGER
- is_active BOOLEAN

Initial configurable shift examples:

| Shift | Start | End |
|---|---|---|
| Morning | 07:00 | 15:00 |
| Afternoon | 15:00 | 23:00 |
| Night | 23:00 | 07:00 (+1 day) |

These are sample values, not mandatory company policies.

### scheduled_shifts

- id UUID PRIMARY KEY
- company_id UUID
- employee_id UUID
- shift_template_id UUID
- work_date DATE
- starts_at TIMESTAMPTZ
- ends_at TIMESTAMPTZ
- status TEXT
- created_at TIMESTAMPTZ

Requirements:

- Shift assignment per employee and date.
- Support overnight shifts.
- Preserve the original work_date.
- Prevent overlapping active shifts.
- Support schedule changes.
- Maintain schedule change history.

## 5.3 Attendance Tables

### attendance_sessions

One attendance session per scheduled shift.

- id UUID PRIMARY KEY
- scheduled_shift_id UUID UNIQUE
- employee_id UUID
- check_in_at TIMESTAMPTZ
- check_out_at TIMESTAMPTZ
- late_minutes INTEGER
- early_leave_minutes INTEGER
- overtime_minutes INTEGER
- status ENUM
- needs_review BOOLEAN
- created_at TIMESTAMPTZ

Attendance statuses:

- present
- late
- incomplete
- absent
- on_leave
- needs_review

### attendance_events

Immutable chronological attendance event records.

- id UUID PRIMARY KEY
- attendance_session_id UUID
- employee_id UUID
- event_type ENUM
- recorded_at TIMESTAMPTZ
- client_captured_at TIMESTAMPTZ
- latitude DOUBLE PRECISION
- longitude DOUBLE PRECISION
- gps_accuracy DOUBLE PRECISION
- distance_from_office DOUBLE PRECISION
- method TEXT
- device_id UUID
- selfie_storage_path TEXT
- risk_flags JSONB
- created_at TIMESTAMPTZ

Event types:

- check_in
- check_out
- admin_correction
- security_flag

Methods:

- gps
- qr_gps
- admin

Do not overwrite original attendance events.

HR corrections must generate separate audit events.

## 5.4 HR Tables

### leave_types

- id UUID PRIMARY KEY
- company_id UUID
- name TEXT
- requires_approval BOOLEAN
- default_annual_quota INTEGER DEFAULT 12

### leave_requests

- id UUID PRIMARY KEY
- employee_id UUID
- leave_type_id UUID
- start_date DATE
- end_date DATE
- reason TEXT
- status TEXT
- approved_by UUID
- created_at TIMESTAMPTZ

### overtime_requests

- id UUID PRIMARY KEY
- employee_id UUID
- scheduled_shift_id UUID
- start_at TIMESTAMPTZ
- end_at TIMESTAMPTZ
- reason TEXT
- status TEXT
- approved_by UUID
- created_at TIMESTAMPTZ

### approval_logs

- id UUID PRIMARY KEY
- request_type TEXT
- request_id UUID
- approver_id UUID
- action TEXT
- notes TEXT
- created_at TIMESTAMPTZ

## 5.5 Security Tables

### qr_challenges

- id UUID PRIMARY KEY
- token_hash TEXT
- issued_at TIMESTAMPTZ
- expires_at TIMESTAMPTZ
- is_active BOOLEAN

### qr_challenge_uses

- id UUID PRIMARY KEY
- challenge_id UUID
- employee_id UUID
- attendance_action TEXT
- used_at TIMESTAMPTZ

### security_events

- id UUID PRIMARY KEY
- employee_id UUID
- event_type TEXT
- severity TEXT
- metadata JSONB
- created_at TIMESTAMPTZ

### audit_logs

- id UUID PRIMARY KEY
- actor_id UUID
- action TEXT
- table_name TEXT
- record_id UUID
- changes JSONB
- created_at TIMESTAMPTZ

## 5.6 Additional Database Requirements

The implementation agent must add:

- Foreign keys.
- Unique constraints.
- Check constraints.
- Required indexes.
- Updated-at triggers where appropriate.
- Audit triggers.
- RLS policies.
- Safe database functions.
- Transaction boundaries.
- Data retention policy.

Never trust data supplied by mobile clients for privileged decisions.

---

# 6. ATTENDANCE BUSINESS LOGIC

## 6.1 Check-in Flow

1. User authenticates.
2. Backend identifies the employee.
3. Backend retrieves the assigned shift.
4. Mobile app captures current location.
5. Mobile app submits coordinates and GPS accuracy.
6. Backend verifies active employee.
7. Backend validates schedule and time window.
8. Backend calculates distance from office.
9. Backend validates GPS accuracy.
10. Backend checks device registration.
11. Backend checks duplicate attendance.
12. Backend creates attendance session if necessary.
13. Backend inserts immutable attendance event.
14. Backend updates session summary.
15. Backend returns transaction result.

All critical operations must be server-side and transactional.

## 6.2 Check-out Flow

1. Authenticate employee.
2. Retrieve existing attendance session.
3. Validate the scheduled shift.
4. Validate check-out time window.
5. Capture current GPS.
6. Validate geofence.
7. Prevent duplicate check-out.
8. Insert check-out event.
9. Update attendance session.
10. Calculate early departure and overtime according to company rules.

## 6.3 Geofencing

Use the Haversine formula to calculate distance.

The backend must compare:

- Office coordinates.
- Submitted coordinates.
- Calculated distance.
- Configured office radius.
- GPS accuracy.

Do not rely on frontend-only geofence validation.

Initial configuration:

- Office radius: 100 meters.
- Maximum GPS accuracy: 50 meters.

Both values must be configurable by HR.

Boundary cases must be reviewed carefully.

## 6.4 Attendance Time Rules

- Use server timestamp as authoritative time.
- Use company timezone for schedule interpretation.
- Apply configurable grace periods.
- Support early check-in windows.
- Prevent check-in outside allowed windows.
- Handle overnight shifts.
- Calculate overtime only according to configured company policy.
- Do not assume overtime is automatically approved.

## 6.5 Offline Behavior

MVP must be online-only.

If internet is unavailable:

- Do not mark attendance as successful.
- Explain the connectivity problem.
- Allow the employee to contact HR.
- Allow HR to perform a documented correction.

Future offline attendance must use pending-review status and must not silently become valid attendance.

---

# 7. ANTI-FRAUD ARCHITECTURE

Implement risk-based security.

Never claim that GPS or device attestation guarantees a fraud-free system.

## 7.1 Security Signals

| Signal | Response |
|---|---|
| GPS accuracy too low | Request retry |
| Outside office radius | Reject |
| Mock location detected | Flag |
| Unregistered device | Registration flow |
| QR expired | Reject |
| QR replay | Reject and log |
| Integrity verification failure | Review |
| Abnormal client/server clock difference | Flag |
| Duplicate attendance | Reject |

## 7.2 Device Binding

- Generate a random installation ID.
- Associate installation ID with employee account.
- Allow authorized device replacement.
- Allow admin to revoke devices.
- Never use IMEI as the device identity.
- Never expose private credentials in client applications.

Device binding is a risk-reduction feature, not proof of human identity.

## 7.3 Android Security

Future integration:

- Google Play Integrity API.
- Mock location signals.
- Root-risk signals where reliably available.
- App signature verification.

## 7.4 iOS Security

Future integration:

- Apple App Attest.
- DeviceCheck where appropriate.
- App integrity verification.

Integrity verification must be performed server-side.

## 7.5 Dynamic QR

Requirements:

- QR token generated by trusted backend.
- Short token expiry, initially 30–60 seconds.
- Token must be unpredictable.
- Token must be cryptographically protected.
- QR must not expose sensitive employee data.
- QR replay must be rejected.
- Record token usage.
- Bind QR validation to employee and attendance action.

QR is an additional presence challenge, not absolute protection against real-time token sharing.

## 7.6 Risk Handling

Use three transaction outcomes:

- accepted
- rejected
- needs_review

HR must be able to inspect suspicious records.

Avoid automatic employee punishment based solely on risk signals.

---

# 8. SECURITY AND DATABASE ACCESS

## 8.1 Authentication

Use Supabase Auth.

Required:

- Login.
- Logout.
- Session management.
- Password reset.
- Account deactivation.

## 8.2 Row Level Security

Enable RLS on all tables accessible through Supabase client APIs.

Policies:

### Employee

- Read own profile.
- Read own schedule.
- Read own attendance.
- Read own requests.
- Create own leave and overtime requests.
- Cannot directly alter attendance timestamps.
- Cannot change role.
- Cannot read other employees' private records.

### Supervisor

- Read assigned team records.
- Approve only authorized requests.
- Cannot grant themselves HR privileges.

### HR Admin

- Manage employees and schedules.
- View company attendance.
- Review attendance corrections.
- Approve leave and overtime.
- View security events.

### Super Admin

- Manage system configuration.
- Manage authorized administrative users.

## 8.3 Privileged Operations

Use trusted server-side functions for:

- Attendance transactions.
- Attendance correction.
- QR challenge generation.
- QR validation.
- Role assignment.
- Device revocation.
- Approval operations.

Never place Supabase service-role credentials in Flutter or React bundles.

## 8.4 Audit Trail

Log:

- Actor.
- Action.
- Target record.
- Previous value.
- New value.
- Reason.
- Timestamp.

Audit records must not be editable by ordinary application users.

## 8.5 Employee Privacy

- No continuous GPS tracking.
- Capture location only during attendance transactions.
- Do not store IMEI.
- Do not collect contacts or unrelated device information.
- Avoid unnecessary biometric data storage.
- Restrict HR access to personal information.

---

# 9. API AND BACKEND FUNCTIONS

Use a consistent response structure.

Example:

```json
{
  "success": true,
  "data": {},
  "error": null
}
```

Error example:

```json
{
  "success": false,
  "data": null,
  "error": {
    "code": "OUTSIDE_GEOFENCE",
    "message": "You are outside the office attendance area."
  }
}
```

Required backend operations:

| Operation | Purpose |
|---|---|
| get_my_profile | Retrieve employee profile |
| get_my_schedule | Retrieve personal schedules |
| check_in | Execute check-in transaction |
| check_out | Execute check-out transaction |
| get_my_attendance | Retrieve personal history |
| get_attendance_detail | Retrieve attendance details |
| submit_leave_request | Create leave request |
| submit_overtime_request | Create overtime request |
| approve_request | Approve authorized request |
| reject_request | Reject authorized request |
| generate_qr | Generate dynamic QR |
| validate_qr | Validate QR challenge |
| register_device | Register installation |
| revoke_device | Revoke installation |
| correct_attendance | HR attendance correction |

Each function must validate authorization and inputs.

Use database transactions for attendance and approval operations.

---

# 10. DEVELOPMENT PHASES

Implement incrementally.

Do not attempt to build the entire application in one task.

## PHASE 0 — Project Foundation

Deliverables:

- Monorepo.
- Flutter project.
- React project.
- Supabase CLI project setup (no Docker, targeting Supabase Cloud Dev project).
- Environment configuration.
- Git configuration.
- Documentation skeleton.
- Development instructions.

Acceptance criteria:

- Mobile app launches.
- Admin web launches.
- Supabase project config initialized & ready to link to Dev project.
- Environment variables are documented.
- No secrets committed to Git.

## PHASE 1 — Database & Authentication

Deliverables:

- Database migrations.
- Core tables.
- RLS policies.
- Role management.
- Authentication.
- Employee CRUD.
- Department management.
- Initial seed data.

Acceptance criteria:

- User can log in.
- User can log out.
- HR can create employees.
- Employees cannot access other employees' private data.
- RLS tests pass.
- Database can be reset and migrated successfully.

## PHASE 2 — Shift Management

Deliverables:

- Shift templates.
- Employee shift assignment.
- Weekly schedule management.
- Overnight shift support.
- Holiday configuration.

Acceptance criteria:

- HR can create morning, afternoon, and night shifts.
- HR can assign shifts to employees.
- Schedule dates are correct.
- Overnight shifts use correct start and end timestamps.
- Overlapping shifts are prevented.

## PHASE 3 — Attendance Engine

Deliverables:

- Employee attendance dashboard.
- GPS capture.
- Geofence validation.
- Check-in.
- Check-out.
- Attendance sessions.
- Attendance events.
- Late calculation.
- Early departure calculation.
- Attendance history.
- Selfie verification (live camera only, ~60–80 KB compression, private Supabase Storage bucket, 90-day retention, visual HR review).

Acceptance criteria:

- Employee can check in within the allowed area.
- Employee outside the radius is rejected.
- Duplicate check-in is prevented.
- Check-out requires a valid check-in.
- Server timestamps are authoritative.
- Night shift attendance works across midnight.
- All attendance events are traceable.

## PHASE 4 — HR Management

Deliverables:

- Leave types.
- Leave requests.
- Overtime requests.
- Approval workflow.
- Approval logs.
- HR attendance corrections.

Acceptance criteria:

- Employee can submit requests.
- Authorized supervisor/HR can approve or reject.
- Unauthorized users cannot approve.
- All decisions are recorded.
- Attendance correction preserves original events.

## PHASE 5 — Security Engine

Deliverables:

- Device registration.
- Device revocation.
- Security event logging.
- GPS anomaly detection.
- Dynamic QR.
- QR replay protection.
- Integrity integration interfaces.
- Risk review dashboard.

Acceptance criteria:

- Expired QR is rejected.
- Reused QR is rejected according to challenge rules.
- Device revocation takes effect.
- Suspicious attendance can be reviewed.
- Security signals are stored.
- No sensitive service credential exists in the client bundle.

## PHASE 6 — Reporting

Deliverables:

- Daily attendance report.
- Monthly attendance report.
- Employee report.
- Late report.
- Absence report.
- Overtime report.
- CSV/Excel export.

Acceptance criteria:

- Report calculations match attendance records.
- Shift boundaries are correct.
- Timezone conversion is correct.
- Exported values match dashboard values.

## PHASE 7 — Testing & Deployment

Deliverables:

- Android APK.
- iOS signed IPA for authorized testing.
- Admin web deployment.
- Supabase cloud deployment.
- Backup procedure.
- Restore procedure.
- Deployment documentation.

Acceptance criteria:

- Android testing passes.
- iOS testing passes.
- Admin dashboard is accessible.
- Database backup can be restored.
- Security policies are verified.
- Production secrets are protected.

---

# 11. TESTING REQUIREMENTS

## Functional Tests

Test:

- Login/logout.
- Employee creation.
- Shift assignment.
- Check-in.
- Check-out.
- Late attendance.
- Leave requests.
- Overtime requests.
- Approval workflow.
- Attendance correction.
- Report generation.

## Security Tests

Test:

- Unauthorized access.
- RLS enforcement.
- Role escalation attempts.
- Duplicate attendance.
- Invalid coordinates.
- Outside geofence.
- Poor GPS accuracy.
- Expired QR.
- QR replay.
- Device revocation.
- Client timestamp manipulation.
- Invalid API payloads.

## Edge Cases

Test:

- Night shift across midnight.
- Daylight/timezone handling.
- Employee deactivation.
- Shift schedule modification.
- Missing check-out.
- Duplicate API requests.
- Internet interruption.
- Multiple devices.
- Employee leave overlapping with schedule.
- HR correction after attendance completion.

## Platform Tests

Android:

- GPS permission.
- Location accuracy.
- App background/resume.
- APK installation.
- Different Android versions.

iOS:

- Location permission.
- Foreground location.
- Signing and provisioning.
- IPA installation.
- Different iOS versions.

---

# 12. UI/UX GUIDELINES

Design direction:

- Modern.
- Minimal.
- Professional.
- Mobile-first.
- Clear attendance status.
- Easy to operate with one hand.

Employee dashboard must prioritize:

1. Current shift.
2. Attendance status.
3. Check-in/out button.
4. Work hours.
5. Recent attendance activity.

Admin dashboard must prioritize:

1. Attendance overview.
2. Employee status.
3. Pending approvals.
4. Attendance exceptions.
5. Reports.

Avoid unnecessary animations and heavy UI libraries.

Maintain consistent typography, spacing, colors, and component behavior.

---

# 13. BACKUP AND OPERATIONS

Required operational procedures:

- Database migration backup.
- Scheduled logical database export where supported.
- Encrypted local backup.
- Backup restoration test.
- Environment separation.
- Error logging.
- Security event monitoring.

Free-tier limitations must be documented.

Do not assume automatic backups are available.

---

# 14. AGENT EXECUTION RULES

The coding agent must follow these instructions.

## General Rules

1. Read this blueprint before implementation.
2. Inspect the existing repository before making changes.
3. Do not overwrite existing work without inspection.
4. Implement one phase at a time.
5. Do not skip migrations or security policies.
6. Do not put business logic in UI components.
7. Do not expose service-role keys.
8. Do not invent environment variables or credentials.
9. Do not introduce paid services without approval.
10. Do not claim a feature is complete without tests.

## Architecture Rules

- Maintain clear separation of concerns.
- Use typed models.
- Validate all backend inputs.
- Use transactions for critical operations.
- Use RLS for data protection.
- Use server timestamps.
- Preserve audit history.
- Use idempotency for attendance requests.
- Use database constraints in addition to application validation.

## Dependency Rules

- Prefer stable maintained packages.
- Pin dependencies.
- Avoid unnecessary dependencies.
- Document why each important dependency exists.
- Do not perform unrelated upgrades.

## Git Rules

Use meaningful commits.

Examples:

- `chore: initialize monorepo`
- `feat: implement authentication`
- `feat: add shift management`
- `feat: implement attendance engine`
- `feat: add leave approval workflow`
- `security: implement attendance validation`
- `test: add attendance integration tests`

## Phase Completion Report

At the end of every phase, report:

1. What was implemented.
2. Files created.
3. Files modified.
4. Database migrations added.
5. Tests executed.
6. Test results.
7. Known limitations.
8. Security considerations.
9. Remaining tasks.
10. Exact next step.

Never mark a phase complete if its acceptance criteria are not satisfied.

---

# 15. INITIAL PROJECT CONFIGURATION

The following values must be configurable.

| Configuration | Initial Value |
|---|---|
| Company timezone | Asia/Jakarta |
| Office radius | 100 meters |
| Maximum GPS accuracy | 50 meters |
| Morning shift | 07:00–15:00 |
| Afternoon shift | 15:00–23:00 |
| Night shift | 23:00–07:00 |
| Attendance mode | GPS + Manual |
| QR mode | Future enhancement |
| Offline attendance | Disabled |
| Employee device | BYOD |
| Target employees | 1–10 |
| Infrastructure | Free tier |

Shift hours and attendance policies are examples and must remain configurable.

---

# 16. OPEN DECISIONS

The following details require confirmation before production configuration:

### Production-Only Values (Pending)
1. Official company name.
2. Office coordinates.
3. Actual office geofence radius (Dev default: 100m).
4. Maximum accepted GPS accuracy (Dev default: 50m).
5. Official working hours for each shift (Dev default: 07:00–15:00, 15:00–23:00, 23:00–07:00).

### Resolved Design Decisions (Configurable in DB)
6. Grace period for late attendance: **15 minutes**.
7. Earliest permitted check-in: **60 minutes** before shift start.
8. Overtime calculation policy: **Counted only from approved overtime requests** (not auto-counted from late check-out).
9. Leave entitlement rules: **Simple configurable annual leave quota per employee (default 12 days/year)**.
10. Approval hierarchy: **Single-step approval** (Supervisors approve/reject own department; HR Admin & Super Admin approve all).
11. Multiple devices: **1 active device per employee** (replacement requires admin reset/approval).
12. QR attendance: **Optional / configurable** in Phase 5.
13. Selfie verification: **Enabled in Phase 3** (live camera only, ~60–80 KB, private bucket, 90-day retention, visual HR review).
14. Supervisor approval authority: **Yes, for their own department**.

Do not invent company policies. Use configurable defaults and document assumptions.

---

# 17. DEFINITION OF DONE

The initial product is considered MVP-ready when:

- Android employee app works.
- iOS employee app works under valid testing provisioning.
- Admin dashboard works.
- Authentication is functional.
- Employee management is functional.
- Morning, afternoon, and night shifts work.
- GPS attendance works.
- Check-in/out validation works server-side.
- Attendance history is correct.
- HR can manage leave and overtime.
- RLS and authorization tests pass.
- Audit logging works.
- Database backup and restoration are documented.
- No paid infrastructure is required for the agreed testing scope.

Anti-fraud enhancements such as dynamic QR, Play Integrity, and App Attest may be completed in subsequent phases, but the security foundation must exist from the beginning.

---

# 18. FIRST EXECUTION TASK

Start with PHASE 0 only.

The agent must:

1. Inspect the current workspace.
2. Create the monorepo structure.
3. Initialize Flutter mobile application.
4. Initialize React + TypeScript + Vite admin application.
5. Initialize Supabase local development.
6. Configure environment templates.
7. Create initial project documentation.
8. Verify that both applications launch.
9. Verify that local Supabase starts.
10. Produce a Phase 0 completion report.

Do not start implementing all application features immediately.

After Phase 0 is complete, proceed to PHASE 1 only after reporting the result and checking the foundation.

---

# END OF PROJECT BLUEPRINT

**Project principle:**

Build a secure, maintainable, privacy-conscious employee attendance and HR system using free and open-source technology wherever practical.

Prioritize correctness, security, and maintainability over implementation speed.

One completed and tested phase is better than several partially implemented modules.