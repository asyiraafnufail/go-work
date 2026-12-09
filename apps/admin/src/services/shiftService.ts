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

  async bulkAssignShifts(
    employeeIds: string[],
    shiftTemplateId: string,
    dates: string[]
  ): Promise<{ succeeded: number; failed: number }> {
    const pairs: Array<{ employeeId: string; workDate: string }> = [];
    for (const employeeId of employeeIds) {
      for (const workDate of dates) {
        pairs.push({ employeeId, workDate });
      }
    }
    let succeeded = 0;
    let failed = 0;
    for (let i = 0; i < pairs.length; i += 10) {
      const batch = pairs.slice(i, i + 10);
      const results = await Promise.allSettled(
        batch.map((p) =>
          this.assignShift(p.employeeId, shiftTemplateId, p.workDate)
        )
      );
      for (const r of results) {
        if (r.status === 'fulfilled') succeeded += 1;
        else failed += 1;
      }
    }
    return { succeeded, failed };
  },

  async createTemplate(
    companyId: string,
    input: {
      name: string;
      start_time: string;
      end_time: string;
      grace_minutes: number;
      early_checkin_minutes: number;
    }
  ): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { error } = await supabase.from('shift_templates').insert({
      company_id: companyId,
      name: input.name.trim(),
      start_time: input.start_time,
      end_time: input.end_time,
      grace_minutes: input.grace_minutes,
      early_checkin_minutes: input.early_checkin_minutes,
    });
    if (error) throw error;
  },

  async toggleTemplateActive(id: string, isActive: boolean): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { error } = await supabase
      .from('shift_templates')
      .update({ is_active: isActive })
      .eq('id', id);
    if (error) throw error;
  },
};
