import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { EmployeeProfile } from '../types/models';

export const authService = {
  async signIn(email: string, password: string) {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;
    return data;
  },

  async signOut() {
    if (!supabase) return;
    const { error } = await supabase.auth.signOut();
    if (error) throw error;
  },

  async resetPassword(email: string) {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { error } = await supabase.auth.resetPasswordForEmail(email, {
      redirectTo: `${window.location.origin}/reset-password`,
    });
    if (error) throw error;
  },

  async updatePassword(newPassword: string) {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { error } = await supabase.auth.updateUser({ password: newPassword });
    if (error) throw error;
  },

  async getMyProfile(): Promise<EmployeeProfile> {
    if (!supabase) throw new Error('Supabase is not configured.');
    const { data, error } = await supabase.rpc('get_my_profile');
    if (error) throw error;
    const res = data as ApiResponse<EmployeeProfile>;
    if (!res.success || !res.data) {
      throw new Error(res.error?.message ?? 'Failed to load profile.');
    }
    return res.data;
  },
};
