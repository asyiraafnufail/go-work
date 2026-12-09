import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { hrService } from '../services/hrService';

export function HrRequestsPage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<'leave' | 'overtime' | 'history'>('leave');
  const [error, setError] = useState<string | null>(null);

  const { data: leaves = [], isLoading: loadingLeaves } = useQuery({
    queryKey: ['leave_requests'],
    queryFn: hrService.listLeaveRequests,
  });

  const { data: overtimes = [], isLoading: loadingOt } = useQuery({
    queryKey: ['overtime_requests'],
    queryFn: hrService.listOvertimeRequests,
  });

  const { data: logs = [] } = useQuery({
    queryKey: ['approval_logs'],
    queryFn: hrService.listApprovalLogs,
  });

  const processMutation = useMutation({
    mutationFn: ({ type, id, action }: { type: 'leave' | 'overtime'; id: string; action: 'approve' | 'reject' }) =>
      hrService.processRequest(type, id, action),
    onSuccess: () => {
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['leave_requests'] });
      queryClient.invalidateQueries({ queryKey: ['overtime_requests'] });
      queryClient.invalidateQueries({ queryKey: ['approval_logs'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Action failed.'),
  });

  return (
    <div className="max-w-5xl space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-2xl font-semibold text-slate-900">HR Requests</h2>
          <p className="text-sm text-slate-600 mt-1">Approve or reject leave and overtime requests.</p>
        </div>
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setTab('leave')}
            className={`px-3 py-1.5 rounded-lg text-sm font-medium ${tab === 'leave' ? 'bg-slate-900 text-white' : 'bg-white border border-slate-200 text-slate-700'}`}
          >
            Leave ({leaves.filter((l) => l.status === 'pending').length})
          </button>
          <button
            type="button"
            onClick={() => setTab('overtime')}
            className={`px-3 py-1.5 rounded-lg text-sm font-medium ${tab === 'overtime' ? 'bg-slate-900 text-white' : 'bg-white border border-slate-200 text-slate-700'}`}
          >
            Overtime ({overtimes.filter((o) => o.status === 'pending').length})
          </button>
          <button
            type="button"
            onClick={() => setTab('history')}
            className={`px-3 py-1.5 rounded-lg text-sm font-medium ${tab === 'history' ? 'bg-slate-900 text-white' : 'bg-white border border-slate-200 text-slate-700'}`}
          >
            Approval History
          </button>
        </div>
      </div>

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      {tab === 'leave' ? (
        <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
          {loadingLeaves ? (
            <p className="p-5 text-sm text-slate-500">Loading leave requests...</p>
          ) : (
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-3 font-medium">Employee</th>
                  <th className="px-4 py-3 font-medium">Type</th>
                  <th className="px-4 py-3 font-medium">Dates</th>
                  <th className="px-4 py-3 font-medium">Reason</th>
                  <th className="px-4 py-3 font-medium">Status</th>
                  <th className="px-4 py-3 font-medium text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {leaves.map((l) => (
                  <tr key={l.id}>
                    <td className="px-4 py-3 font-medium text-slate-900">{l.employee_name}</td>
                    <td className="px-4 py-3 text-slate-600">{l.leave_type_name}</td>
                    <td className="px-4 py-3 font-mono text-xs">{l.start_date} → {l.end_date}</td>
                    <td className="px-4 py-3 text-slate-600">{l.reason}</td>
                    <td className="px-4 py-3">
                      <span className="px-2 py-0.5 rounded-full text-xs bg-slate-100 text-slate-700">{l.status}</span>
                    </td>
                    <td className="px-4 py-3 text-right space-x-2">
                      {l.status === 'pending' && (
                        <>
                          <button
                            type="button"
                            onClick={() => processMutation.mutate({ type: 'leave', id: l.id, action: 'approve' })}
                            className="text-xs font-medium text-emerald-700 underline"
                          >
                            Approve
                          </button>
                          <button
                            type="button"
                            onClick={() => processMutation.mutate({ type: 'leave', id: l.id, action: 'reject' })}
                            className="text-xs font-medium text-red-700 underline"
                          >
                            Reject
                          </button>
                        </>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      ) : tab === 'overtime' ? (
        <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
          {loadingOt ? (
            <p className="p-5 text-sm text-slate-500">Loading overtime requests...</p>
          ) : (
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-3 font-medium">Employee</th>
                  <th className="px-4 py-3 font-medium">Window</th>
                  <th className="px-4 py-3 font-medium">Reason</th>
                  <th className="px-4 py-3 font-medium">Status</th>
                  <th className="px-4 py-3 font-medium text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {overtimes.map((o) => (
                  <tr key={o.id}>
                    <td className="px-4 py-3 font-medium text-slate-900">{o.employee_name}</td>
                    <td className="px-4 py-3 font-mono text-xs">
                      {new Date(o.start_at).toLocaleString()} → {new Date(o.end_at).toLocaleString()}
                    </td>
                    <td className="px-4 py-3 text-slate-600">{o.reason}</td>
                    <td className="px-4 py-3">
                      <span className="px-2 py-0.5 rounded-full text-xs bg-slate-100 text-slate-700">{o.status}</span>
                    </td>
                    <td className="px-4 py-3 text-right space-x-2">
                      {o.status === 'pending' && (
                        <>
                          <button
                            type="button"
                            onClick={() => processMutation.mutate({ type: 'overtime', id: o.id, action: 'approve' })}
                            className="text-xs font-medium text-emerald-700 underline"
                          >
                            Approve
                          </button>
                          <button
                            type="button"
                            onClick={() => processMutation.mutate({ type: 'overtime', id: o.id, action: 'reject' })}
                            className="text-xs font-medium text-red-700 underline"
                          >
                            Reject
                          </button>
                        </>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      ) : (
        <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
              <tr>
                <th className="px-4 py-3 font-medium">Time</th>
                <th className="px-4 py-3 font-medium">Type</th>
                <th className="px-4 py-3 font-medium">Action</th>
                <th className="px-4 py-3 font-medium">Approver</th>
                <th className="px-4 py-3 font-medium">Notes</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {logs.map((log) => (
                <tr key={log.id}>
                  <td className="px-4 py-3 font-mono text-xs">{new Date(log.created_at).toLocaleString()}</td>
                  <td className="px-4 py-3 text-slate-600">{log.request_type}</td>
                  <td className="px-4 py-3">
                    <span className={`px-2 py-0.5 rounded-full text-xs ${log.action === 'approved' ? 'bg-emerald-50 text-emerald-700' : 'bg-red-50 text-red-700'}`}>
                      {log.action}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-slate-900">{log.approver_name}</td>
                  <td className="px-4 py-3 text-slate-600">{log.notes ?? '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
