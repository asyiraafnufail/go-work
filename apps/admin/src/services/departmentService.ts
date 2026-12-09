import { supabase } from './supabase';
import type { Department } from '../types/models';

export const departmentService = {
  async listDepartments(): Promise<Department[]> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase
      .from('departments')
      .select('id, company_id, name, created_at')
      .order('name', { ascending: true });
    if (error) throw error;
    return (data ?? []) as Department[];
  },

  async createDepartment(companyId: string, name: string): Promise<Department> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase
      .from('departments')
      .insert({ company_id: companyId, name: name.trim() })
      .select('id, company_id, name, created_at')
      .single();
    if (error) throw error;
    return data as Department;
  },

  async updateDepartment(id: string, name: string): Promise<Department> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase
      .from('departments')
      .update({ name: name.trim() })
      .eq('id', id)
      .select('id, company_id, name, created_at')
      .single();
    if (error) throw error;
    return data as Department;
  },

  async deleteDepartment(id: string): Promise<void> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { error } = await supabase.from('departments').delete().eq('id', id);
    if (error) throw error;
  },
};
