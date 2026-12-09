import { supabase } from './supabase';
import type { ApiResponse } from '../types/api';
import type { DeviceRegistration, QrChallengeData, SecurityEvent } from '../types/models';

export const securityService = {
  async listDevices(): Promise<DeviceRegistration[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('device_registrations')
      .select('id, employee_id, installation_id, platform, device_name, registered_at, last_seen_at, revoked_at, profiles(full_name)')
      .order('registered_at', { ascending: false });
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      employee_id: row.employee_id,
      installation_id: row.installation_id,
      platform: row.platform as 'android' | 'ios',
      device_name: row.device_name,
      registered_at: row.registered_at,
      last_seen_at: row.last_seen_at,
      revoked_at: row.revoked_at,
      employee_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
    }));
  },

  async revokeDevice(deviceId: string, reason?: string): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('revoke_device', {
      p_device_id: deviceId,
      p_reason: reason ?? 'Revoked from Security Dashboard',
    });
    if (error) throw error;
    const res = data as ApiResponse<unknown>;
    if (!res.success) throw new Error(res.error?.message ?? 'Failed to revoke device.');
  },

  async listSecurityEvents(): Promise<SecurityEvent[]> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase
      .from('security_events')
      .select('id, employee_id, event_type, severity, metadata, created_at, profiles(full_name)')
      .order('created_at', { ascending: false })
      .limit(50);
    if (error) throw error;
    return (data ?? []).map((row) => ({
      id: row.id,
      employee_id: row.employee_id,
      event_type: row.event_type,
      severity: row.severity as SecurityEvent['severity'],
      metadata: (row.metadata ?? {}) as Record<string, unknown>,
      created_at: row.created_at,
      employee_name: (row.profiles as unknown as { full_name: string } | null)?.full_name ?? '-',
    }));
  },

  async generateQr(): Promise<QrChallengeData> {
    if (!supabase) throw new Error('Supabase not configured.');
    const { data, error } = await supabase.rpc('generate_qr');
    if (error) throw error;
    const res = data as ApiResponse<QrChallengeData>;
    if (!res.success || !res.data) throw new Error(res.error?.message ?? 'Failed to generate QR.');
    return res.data;
  },
};
