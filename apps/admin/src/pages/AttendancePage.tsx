import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { attendanceService } from '../services/attendanceService';
import { useAuth } from '../hooks/useAuth';
import type { AttendanceEvent, AttendanceSession, AttendanceStatus } from '../types/models';

export function AttendancePage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const [filterReview, setFilterReview] = useState(false);
  const [selected, setSelected] = useState<AttendanceSession | null>(null);
  const [events, setEvents] = useState<AttendanceEvent[]>([]);
  const [selfieUrl, setSelfieUrl] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const [newStatus, setNewStatus] = useState<AttendanceStatus>('present');
  const [error, setError] = useState<string | null>(null);

  const { data: sessions = [], isLoading } = useQuery({
    queryKey: ['attendance_sessions'],
    queryFn: attendanceService.listSessions,
  });

  const openDetail = async (s: AttendanceSession) => {
    setSelected(s);
    setNewStatus(s.status);
    setReason('');
    setSelfieUrl(null);
    const evs = await attendanceService.listEvents(s.id);
    setEvents(evs);
    const withSelfie = evs.find((e) => e.selfie_storage_path);
    if (withSelfie?.selfie_storage_path) {
      const url = await attendanceService.getSelfieSignedUrl(withSelfie.selfie_storage_path);
      setSelfieUrl(url);
    }
  };

  const correctMutation = useMutation({
    mutationFn: () =>
      attendanceService.correctAttendance(
        selected!.id,
        selected!.check_in_at,
        selected!.check_out_at,
        newStatus,
        reason
      ),
    onSuccess: () => {
      setSelected(null);
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['attendance_sessions'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to correct attendance.'),
  });

  const visible = filterReview ? sessions.filter((s) => s.needs_review) : sessions;

  return (
    <div className="max-w-5xl space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-2xl font-semibold text-slate-900">Attendance</h2>
          <p className="text-sm text-slate-600 mt-1">Daily sessions, anomaly review, and HR corrections.</p>
        </div>
        <label className="inline-flex items-center gap-2 text-sm text-slate-700">
          <input
            type="checkbox"
            checked={filterReview}
            onChange={(e) => setFilterReview(e.target.checked)}
          />
          Needs Review Only
        </label>
      </div>

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
        {isLoading ? (
          <p className="p-5 text-sm text-slate-500">Loading attendance...</p>
        ) : visible.length === 0 ? (
          <p className="p-5 text-sm text-slate-500">No attendance records.</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
              <tr>
                <th className="px-4 py-3 font-medium">Date</th>
                <th className="px-4 py-3 font-medium">Employee</th>
                <th className="px-4 py-3 font-medium">Shift</th>
                <th className="px-4 py-3 font-medium">Late</th>
                <th className="px-4 py-3 font-medium">Status</th>
                <th className="px-4 py-3 font-medium text-right">Detail</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {visible.map((s) => (
                <tr key={s.id}>
                  <td className="px-4 py-3 font-mono text-xs">{s.work_date}</td>
                  <td className="px-4 py-3 font-medium text-slate-900">{s.employee_name}</td>
                  <td className="px-4 py-3 text-slate-600">{s.shift_name}</td>
                  <td className="px-4 py-3 text-slate-600">{s.late_minutes}m</td>
                  <td className="px-4 py-3">
                    <span
                      className={`px-2 py-0.5 rounded-full text-xs ${
                        s.needs_review
                          ? 'bg-amber-50 text-amber-700'
                          : s.status === 'late'
                          ? 'bg-orange-50 text-orange-700'
                          : 'bg-emerald-50 text-emerald-700'
                      }`}
                    >
                      {s.status}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-right">
                    <button
                      type="button"
                      onClick={() => openDetail(s)}
                      className="text-xs font-medium text-slate-700 underline"
                    >
                      Inspect
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {selected && (
        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="font-semibold text-slate-900">
              {selected.employee_name} — {selected.work_date} ({selected.shift_name})
            </h3>
            <button type="button" onClick={() => setSelected(null)} className="text-xs text-slate-500 underline">
              Close
            </button>
          </div>

          {selfieUrl && (
            <div>
              <p className="text-xs text-slate-500 mb-1">Check-in/out Selfie (Private Bucket):</p>
              <img src={selfieUrl} alt="Attendance selfie" className="w-40 h-40 object-cover rounded-lg border" />
            </div>
          )}

          <div className="space-y-1 text-xs text-slate-600">
            {events.map((ev) => (
              <div key={ev.id} className="p-2 bg-slate-50 rounded-md">
                <strong>{ev.event_type}</strong> at {new Date(ev.recorded_at).toLocaleString()}
                {ev.distance_from_office != null && ` • ${Math.round(ev.distance_from_office)}m from office`}
                {ev.notes && ` • Note: ${ev.notes}`}
              </div>
            ))}
          </div>

          {isAdmin && (
            <div className="border-t border-slate-200 pt-4 flex flex-wrap gap-3 items-end">
              <div>
                <label className="block text-xs text-slate-500 mb-1">New Status</label>
                <select
                  value={newStatus}
                  onChange={(e) => setNewStatus(e.target.value as AttendanceStatus)}
                  className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
                >
                  <option value="present">present</option>
                  <option value="late">late</option>
                  <option value="incomplete">incomplete</option>
                  <option value="absent">absent</option>
                  <option value="on_leave">on_leave</option>
                </select>
              </div>
              <div className="flex-1 min-w-52">
                <label className="block text-xs text-slate-500 mb-1">Mandatory Correction Reason</label>
                <input
                  type="text"
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                  placeholder="e.g. Verified on-site with supervisor"
                  className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm"
                />
              </div>
              <button
                type="button"
                disabled={!reason.trim() || correctMutation.isPending}
                onClick={() => correctMutation.mutate()}
                className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium disabled:opacity-50"
              >
                Save Correction
              </button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
