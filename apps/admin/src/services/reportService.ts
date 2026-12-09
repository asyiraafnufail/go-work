import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';

export interface AttendanceReportRow {
  shift_id: string;
  work_date: string;
  employee_id: string;
  employee_code: string;
  full_name: string;
  department_name: string;
  shift_name: string;
  check_in_local: string | null;
  check_out_local: string | null;
  late_minutes: number;
  early_leave_minutes: number;
  overtime_minutes: number;
  effective_status: string;
}

export interface MonthlyEmployeeSummary {
  employee_id: string;
  employee_code: string;
  full_name: string;
  department_name: string;
  total_shifts: number;
  present_days: number;
  late_days: number;
  absent_days: number;
  on_leave_days: number;
  needs_review_days: number;
  total_late_minutes: number;
  total_early_leave_minutes: number;
  total_overtime_minutes: number;
}

export const reportService = {
  async getAttendanceReport(
    from: string,
    to: string,
    employeeId?: string
  ): Promise<{ timezone: string; rows: AttendanceReportRow[] }> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('get_attendance_report', {
      p_from: from,
      p_to: to,
      p_employee_id: employeeId || null,
    });
    if (error) throw error;
    const res = data as ApiResponse<{ timezone: string; rows: AttendanceReportRow[] }>;
    if (!res.success || !res.data) {
      throw new Error(res.error?.message ?? 'Failed to load attendance report.');
    }
    return res.data;
  },

  async getMonthlySummary(year: number, month: number): Promise<MonthlyEmployeeSummary[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('get_monthly_employee_summary', {
      p_year: year,
      p_month: month,
    });
    if (error) throw error;
    const res = data as ApiResponse<MonthlyEmployeeSummary[]>;
    if (!res.success || !res.data) {
      throw new Error(res.error?.message ?? 'Failed to load monthly summary.');
    }
    return res.data;
  },

  downloadCsv(filename: string, headers: string[], rows: (string | number | null)[][]) {
    const escapeCell = (val: string | number | null) => {
      const str = val == null ? '' : String(val);
      return `"${str.replace(/"/g, '""')}"`;
    };
    const lines = [headers.map(escapeCell).join(','), ...rows.map((r) => r.map(escapeCell).join(','))];
    const csv = '\uFEFF' + lines.join('\r\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
  },
};
