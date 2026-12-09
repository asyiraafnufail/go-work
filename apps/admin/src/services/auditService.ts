import { supabase } from './supabase';

export interface AuditLogItem {
  id: string;
  action: string;
  table_name: string;
  record_id: string | null;
  changes: Record<string, unknown>;
  reason: string | null;
  created_at: string;
  actor_name: string;
  actor_code: string | null;
}

export const auditService = {
  async listAuditLogs(filters?: {
    tableName?: string;
    action?: string;
  }): Promise<AuditLogItem[]> {
    if (!supabase) throw new Error('Supabase is not configured.');
    let query = supabase
      .from('audit_logs')
      .select('id, action, table_name, record_id, changes, reason, created_at, profiles(full_name, employee_code)')
      .order('created_at', { ascending: false })
      .limit(100);

    if (filters?.tableName) {
      query = query.eq('table_name', filters.tableName);
    }
    if (filters?.action?.trim()) {
      query = query.ilike('action', `%${filters.action.trim()}%`);
    }

    const { data, error } = await query;
    if (error) throw error;

    return (data ?? []).map((row) => {
      const actor = row.profiles as unknown as {
        full_name: string;
        employee_code: string;
      } | null;
      return {
        id: row.id as string,
        action: row.action as string,
        table_name: row.table_name as string,
        record_id: (row.record_id as string | null) ?? null,
        changes: (row.changes as Record<string, unknown>) ?? {},
        reason: (row.reason as string | null) ?? null,
        created_at: row.created_at as string,
        actor_name: actor?.full_name ?? 'System',
        actor_code: actor?.employee_code ?? null,
      };
    });
  },
};
