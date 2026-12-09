# Product Requirements

- **Scope**: Employee Attendance & HR Management System (Single-office, 1–10 employees, BYOD Android/iOS + Web Admin).
- **Roles**: `super_admin`, `hr_admin`, `supervisor`, `employee`.
- **Core Pillars**:
  1. Attendance Management (GPS + Haversine geofencing, 3 shifts + overnight, late/early departure, approved-only overtime, selfie verification in Phase 3).
  2. HR Management (Employee/department CRUD, single-step leave/overtime approval, 12-day default annual leave quota, HR corrections with audit).
  3. Attendance Security (1 active device binding, risk signals -> `needs_review`, optional Dynamic QR in Phase 5).
