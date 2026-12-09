import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { CreateEmployeeInput, EmployeeProfile, UserRole } from '../types/models';

export const employeeService = {
  async listEmployees(): Promise<EmployeeProfile[]> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase
      .from('profiles')
      .select('id, company_id, department_id, employee_code, full_name, email, role, is_active, annual_leave_quota, departments(name)')
      .order('employee_code', { ascending: true });
    if (error) {
      let msg = error.message;
      try {
        const ctx = (error as unknown as { context?: { json?: () => Promise<ApiResponse<unknown>> } }).context;
        if (ctx?.json) {
          const parsed = await ctx.json();
          if (parsed?.error?.message) msg = parsed.error.message;
        }
      } catch {
        // fallback to default error.message
      }
      throw new Error(msg);
    }

    return (data ?? []).map((row) => {
      const dept = row.departments as unknown as { name: string } | null;
      return {
        id: row.id,
        company_id: row.company_id,
        department_id: row.department_id,
        employee_code: row.employee_code,
        full_name: row.full_name,
        email: row.email,
        role: row.role as UserRole,
        is_active: row.is_active,
        annual_leave_quota: row.annual_leave_quota,
        department_name: dept?.name ?? null,
      };
    });
  },

  async createEmployee(input: CreateEmployeeInput): Promise<EmployeeProfile> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase.functions.invoke('admin-create-employee', {
      body: input,
    });
    if (error) {
      let msg = error.message;
      try {
        const ctx = (error as unknown as { context?: { json?: () => Promise<ApiResponse<unknown>> } }).context;
        if (ctx?.json) {
          const parsed = await ctx.json();
          if (parsed?.error?.message) msg = parsed.error.message;
        }
      } catch {
        // fallback to default error.message
      }
      throw new Error(msg);
    }
    const res = data as ApiResponse<EmployeeProfile>;
    if (!res.success || !res.data) {
      throw new Error(res.error?.message ?? 'Failed to create employee.');
    }
    return res.data;
  },

  async updateEmployee(
    id: string,
    updates: { full_name: string; department_id: string | null; annual_leave_quota: number }
  ): Promise<void> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { error } = await supabase
      .from('profiles')
      .update({
        full_name: updates.full_name.trim(),
        department_id: updates.department_id,
        annual_leave_quota: updates.annual_leave_quota,
      })
      .eq('id', id);
    if (error) {
      let msg = error.message;
      try {
        const ctx = (error as unknown as { context?: { json?: () => Promise<ApiResponse<unknown>> } }).context;
        if (ctx?.json) {
          const parsed = await ctx.json();
          if (parsed?.error?.message) msg = parsed.error.message;
        }
      } catch {
        // fallback to default error.message
      }
      throw new Error(msg);
    }
  },

  async updateEmployeeRole(employeeId: string, newRole: UserRole, reason?: string): Promise<void> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase.rpc('update_employee_role', {
      p_employee_id: employeeId,
      p_new_role: newRole,
      p_reason: reason ?? null,
    });
    if (error) {
      let msg = error.message;
      try {
        const ctx = (error as unknown as { context?: { json?: () => Promise<ApiResponse<unknown>> } }).context;
        if (ctx?.json) {
          const parsed = await ctx.json();
          if (parsed?.error?.message) msg = parsed.error.message;
        }
      } catch {
        // fallback to default error.message
      }
      throw new Error(msg);
    }
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? 'Failed to update role.');
  },

  async setEmployeeActive(employeeId: string, isActive: boolean, reason?: string): Promise<void> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase.rpc('set_employee_active', {
      p_employee_id: employeeId,
      p_is_active: isActive,
      p_reason: reason ?? null,
    });
    if (error) {
      let msg = error.message;
      try {
        const ctx = (error as unknown as { context?: { json?: () => Promise<ApiResponse<unknown>> } }).context;
        if (ctx?.json) {
          const parsed = await ctx.json();
          if (parsed?.error?.message) msg = parsed.error.message;
        }
      } catch {
        // fallback to default error.message
      }
      throw new Error(msg);
    }
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? 'Failed to update status.');
  },
};
