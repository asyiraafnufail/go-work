import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { auditService } from '../services/auditService';

const TABLE_OPTIONS = [
  '',
  'profiles',
  'companies',
  'departments',
  'shift_templates',
  'scheduled_shifts',
  'attendance_sessions',
  'leave_requests',
  'overtime_requests',
  'device_registrations',
];

export function AuditLogsPage() {
  const [tableName, setTableName] = useState('');
  const [actionFilter, setActionFilter] = useState('');

  const { data: logs = [], isLoading, error } = useQuery({
    queryKey: ['audit_logs', tableName, actionFilter],
    queryFn: () =>
      auditService.listAuditLogs({
        tableName: tableName || undefined,
        action: actionFilter || undefined,
      }),
  });

  return (
    <div className="max-w-6xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Audit Logs</h2>
        <p className="text-sm text-slate-600 mt-1">
          Immutable trail of administrative and system changes.
        </p>
      </div>

      <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-wrap gap-3 items-end">
        <div>
          <label className="block text-xs text-slate-500 mb-1">Table</label>
          <select
            value={tableName}
            onChange={(e) => setTableName(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
          >
            {TABLE_OPTIONS.map((t) => (
              <option key={t || 'all'} value={t}>
                {t || 'All tables'}
              </option>
            ))}
          </select>
        </div>
        <div className="flex-1 min-w-48">
          <label className="block text-xs text-slate-500 mb-1">Action contains</label>
          <input
            type="text"
            value={actionFilter}
            onChange={(e) => setActionFilter(e.target.value)}
            placeholder="e.g. update, revoke, approve..."
            className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm"
          />
        </div>
      </div>

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">
          {error instanceof Error ? error.message : 'Failed to load audit logs.'}
        </div>
      )}

      <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
        {isLoading ? (
          <p className="p-5 text-sm text-slate-500">Loading audit logs...</p>
        ) : logs.length === 0 ? (
          <p className="p-5 text-sm text-slate-500">No audit logs found.</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
              <tr>
                <th className="px-4 py-3 font-medium">Time</th>
                <th className="px-4 py-3 font-medium">Actor</th>
                <th className="px-4 py-3 font-medium">Action</th>
                <th className="px-4 py-3 font-medium">Table</th>
                <th className="px-4 py-3 font-medium">Record</th>
                <th className="px-4 py-3 font-medium">Changes / Reason</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {logs.map((log) => (
                <tr key={log.id} className="align-top">
                  <td className="px-4 py-3 text-xs font-mono text-slate-600 whitespace-nowrap">
                    {new Date(log.created_at).toLocaleString()}
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-medium text-slate-900">{log.actor_name}</div>
                    {log.actor_code && (
                      <div className="text-xs text-slate-500">{log.actor_code}</div>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-indigo-50 text-indigo-700">
                      {log.action}
                    </span>
                  </td>
                  <td className="px-4 py-3 font-mono text-xs text-slate-700">
                    {log.table_name}
                  </td>
                  <td className="px-4 py-3 font-mono text-xs text-slate-500">
                    {log.record_id ? `${log.record_id.slice(0, 8)}…` : '-'}
                  </td>
                  <td className="px-4 py-3 text-xs text-slate-600 max-w-md">
                    {log.reason && (
                      <p className="font-medium text-slate-800 mb-1">{log.reason}</p>
                    )}
                    <pre className="bg-slate-50 border border-slate-200 rounded p-2 overflow-x-auto text-[11px]">
                      {JSON.stringify(log.changes, null, 2)}
                    </pre>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  );
}
