import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { AttendanceEvent, AttendanceSession, AttendanceStatus } from '../types/models';

export const attendanceService = {
  async listSessions(): Promise<AttendanceSession[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('attendance_sessions')
      .select('id, scheduled_shift_id, employee_id, check_in_at, check_out_at, late_minutes, early_leave_minutes, overtime_minutes, status, needs_review, profiles(full_name), scheduled_shifts(work_date, shift_templates(name))')
      .order('created_at', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => {
      const emp = row.profiles as unknown as { full_name: string } | null;
      const shift = row.scheduled_shifts as unknown as { work_date: string; shift_templates: { name: string } | null } | null;
      return {
        id: row.id,
        scheduled_shift_id: row.scheduled_shift_id,
        employee_id: row.employee_id,
        check_in_at: row.check_in_at,
        check_out_at: row.check_out_at,
        late_minutes: row.late_minutes,
        early_leave_minutes: row.early_leave_minutes,
        overtime_minutes: row.overtime_minutes,
        status: row.status as AttendanceStatus,
        needs_review: row.needs_review,
        employee_name: emp?.full_name ?? '-',
        work_date: shift?.work_date ?? '-',
        shift_name: shift?.shift_templates?.name ?? '-',
      };
    });
  },

  async listEvents(sessionId: string): Promise<AttendanceEvent[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('attendance_events')
      .select('id, event_type, recorded_at, distance_from_office, gps_accuracy, selfie_storage_path, risk_flags, notes')
      .eq('attendance_session_id', sessionId)
      .order('recorded_at', { ascending: true });
    if (error) throw error;
    return (data ?? []) as AttendanceEvent[];
  },

  async getSelfieSignedUrl(path: string): Promise<string | null> {
    if (!supabase) return null;
    const { data, error } = await supabase.storage.from('attendance-selfies').createSignedUrl(path, 300);
    if (error) return null;
    return data.signedUrl;
  },

  async correctAttendance(
    sessionId: string,
    checkInAt: string | null,
    checkOutAt: string | null,
    status: AttendanceStatus,
    reason: string
  ): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('correct_attendance', {
      p_session_id: sessionId,
      p_check_in_at: checkInAt,
      p_check_out_at: checkOutAt,
      p_status: status,
      p_reason: reason,
    });
    if (error) throw error;
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? 'Failed to correct attendance.');
  },
};
