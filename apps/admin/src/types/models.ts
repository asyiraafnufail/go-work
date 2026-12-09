export type UserRole = 'super_admin' | 'hr_admin' | 'supervisor' | 'employee';

export interface Department {
  id: string;
  company_id: string;
  name: string;
  created_at: string;
}

export interface EmployeeProfile {
  id: string;
  company_id: string;
  department_id: string | null;
  employee_code: string;
  full_name: string;
  email: string;
  role: UserRole;
  is_active: boolean;
  annual_leave_quota: number;
  department_name?: string | null;
  company_name?: string;
  company_timezone?: string;
}

export interface CreateEmployeeInput {
  email: string;
  password: string;
  full_name: string;
  employee_code: string;
  department_id: string | null;
  role: UserRole;
  annual_leave_quota: number;
}

export interface ShiftTemplate {
  id: string;
  company_id: string;
  name: string;
  start_time: string;
  end_time: string;
  is_overnight: boolean;
  grace_minutes: number;
  early_checkin_minutes: number;
  is_active: boolean;
}

export interface ScheduledShift {
  id: string;
  employee_id: string;
  shift_template_id: string;
  work_date: string;
  starts_at: string;
  ends_at: string;
  status: string;
  employee_name?: string;
  shift_name?: string;
}

export type AttendanceStatus = 'present' | 'late' | 'incomplete' | 'absent' | 'on_leave' | 'needs_review';

export interface AttendanceSession {
  id: string;
  scheduled_shift_id: string;
  employee_id: string;
  check_in_at: string | null;
  check_out_at: string | null;
  late_minutes: number;
  early_leave_minutes: number;
  overtime_minutes: number;
  status: AttendanceStatus;
  needs_review: boolean;
  employee_name?: string;
  work_date?: string;
  shift_name?: string;
}

export interface AttendanceEvent {
  id: string;
  event_type: string;
  recorded_at: string;
  distance_from_office: number | null;
  gps_accuracy: number | null;
  selfie_storage_path: string | null;
  risk_flags: string[];
  notes: string | null;
}

export interface LeaveRequest {
  id: string;
  employee_id: string;
  leave_type_id: string;
  start_date: string;
  end_date: string;
  reason: string;
  status: 'pending' | 'approved' | 'rejected';
  created_at: string;
  employee_name?: string;
  leave_type_name?: string;
}

export interface OvertimeRequest {
  id: string;
  employee_id: string;
  scheduled_shift_id: string | null;
  start_at: string;
  end_at: string;
  reason: string;
  status: 'pending' | 'approved' | 'rejected';
  created_at: string;
  employee_name?: string;
}

export interface Company {
  id: string;
  name: string;
  timezone: string;
  office_latitude: number;
  office_longitude: number;
  office_radius_meters: number;
  max_gps_accuracy_meters: number;
}

export interface Holiday {
  id: string;
  company_id: string;
  holiday_date: string;
  name: string;
}
