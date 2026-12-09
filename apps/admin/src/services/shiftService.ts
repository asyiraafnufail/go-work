import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { ScheduledShift, ShiftTemplate } from '../types/models';

export const shiftService = {
  async listTemplates(): Promise<ShiftTemplate[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('shift_templates')
      .select('*')
      .order('start_time', { ascending: true });
    if (error) throw error;
    return (data ?? []) as ShiftTemplate[];
  },

  async listScheduledShifts(): Promise<ScheduledShift[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('scheduled_shifts')
      .select('id, employee_id, shift_template_id, work_date, starts_at, ends_at, status, profiles(full_name), shift_templates(name)')
      .order('work_date', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      employee_id: row.employee_id,
      shift_template_id: row.shift_template_id,
      work_date: row.work_date,
      starts_at: row.starts_at,
      ends_at: row.ends_at,
      status: row.status,
      employee_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
      shift_name: (row.shift_templates as unknown as { name: string } | null)?.name ?? '-',
    }));
  },

  async assignShift(employeeId: string, shiftTemplateId: string, workDate: string): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('assign_shift', {
      p_employee_id: employeeId,
      p_shift_template_id: shiftTemplateId,
      p_work_date: workDate,
    });
    if (error) throw error;
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? 'Failed to assign shift.');
  },
};
