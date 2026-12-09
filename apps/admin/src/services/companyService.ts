import { supabase } from './supabase';
import type { Company, Holiday } from '../types/models';

export const companyService = {
  async getMyCompany(): Promise<Company | null> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('companies')
      .select('id, name, timezone, office_latitude, office_longitude, office_radius_meters, max_gps_accuracy_meters, require_qr_attendance, qr_expiry_seconds')
      .limit(1)
      .maybeSingle();
    if (error) throw error;
    return data as Company | null;
  },

  async updateCompany(
    id: string,
    updates: Omit<Company, 'id'>
  ): Promise<Company> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('companies')
      .update(updates)
      .eq('id', id)
      .select('id, name, timezone, office_latitude, office_longitude, office_radius_meters, max_gps_accuracy_meters, require_qr_attendance, qr_expiry_seconds')
      .single();
    if (error) throw error;
    return data as Company;
  },

  async listHolidays(): Promise<Holiday[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('holidays')
      .select('id, company_id, holiday_date, name')
      .order('holiday_date', { ascending: true });
    if (error) throw error;
    return (data ?? []) as Holiday[];
  },

  async createHoliday(companyId: string, holidayDate: string, name: string): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { error } = await supabase.from('holidays').insert({
      company_id: companyId,
      holiday_date: holidayDate,
      name: name.trim(),
    });
    if (error) throw error;
  },

  async deleteHoliday(id: string): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { error } = await supabase.from('holidays').delete().eq('id', id);
    if (error) throw error;
  },
};
