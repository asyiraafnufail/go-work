import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { ApprovalLog, LeaveRequest, OvertimeRequest } from '../types/models';

export const hrService = {
  async listLeaveRequests(): Promise<LeaveRequest[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('leave_requests')
      .select('id, employee_id, leave_type_id, start_date, end_date, reason, status, created_at, profiles!leave_requests_employee_id_fkey(full_name), leave_types(name)')
      .order('created_at', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      employee_id: row.employee_id,
      leave_type_id: row.leave_type_id,
      start_date: row.start_date,
      end_date: row.end_date,
      reason: row.reason,
      status: row.status as LeaveRequest['status'],
      created_at: row.created_at,
      employee_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
      leave_type_name: (row.leave_types as unknown as { name: string } | null)?.name ?? '-',
    }));
  },

  async listOvertimeRequests(): Promise<OvertimeRequest[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('overtime_requests')
      .select('id, employee_id, scheduled_shift_id, start_at, end_at, reason, status, created_at, profiles!overtime_requests_employee_id_fkey(full_name)')
      .order('created_at', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      employee_id: row.employee_id,
      scheduled_shift_id: row.scheduled_shift_id,
      start_at: row.start_at,
      end_at: row.end_at,
      reason: row.reason,
      status: row.status as OvertimeRequest['status'],
      created_at: row.created_at,
      employee_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
    }));
  },

  async processRequest(type: 'leave' | 'overtime', id: string, action: 'approve' | 'reject', notes?: string): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const rpcName = action === 'approve' ? 'approve_request' : 'reject_request';
    const { data, error } = await supabase.rpc(rpcName, {
      p_request_type: type,
      p_request_id: id,
      p_notes: notes ?? null,
    });
    if (error) throw error;
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? `Failed to ${action} request.`);
  },

  async listApprovalLogs(): Promise<ApprovalLog[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('approval_logs')
      .select('id, request_type, request_id, action, notes, created_at, profiles(full_name)')
      .order('created_at', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      request_type: row.request_type as 'leave' | 'overtime',
      request_id: row.request_id,
      action: row.action as 'approved' | 'rejected',
      notes: row.notes,
      created_at: row.created_at,
      approver_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
    }));
  },
};
