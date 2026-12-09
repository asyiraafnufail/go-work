import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CalendarPlus } from 'lucide-react';
import { shiftService } from '../services/shiftService';
import { employeeService } from '../services/employeeService';
import { departmentService } from '../services/departmentService';
import { useAuth } from '../hooks/useAuth';

export function ShiftsPage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const [employeeId, setEmployeeId] = useState('');
  const [templateId, setTemplateId] = useState('');
  const [workDate, setWorkDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [showTplForm, setShowTplForm] = useState(false);
  const [showBulkForm, setShowBulkForm] = useState(false);
  const [bulkDeptId, setBulkDeptId] = useState('');
  const [bulkTplId, setBulkTplId] = useState('');
  const [bulkStartDate, setBulkStartDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [bulkDays, setBulkDays] = useState('5');
  const [skipWeekends, setSkipWeekends] = useState(true);
  const [bulkResult, setBulkResult] = useState<string | null>(null);
  const [tplName, setTplName] = useState('');
  const [tplStart, setTplStart] = useState('08:00');
  const [tplEnd, setTplEnd] = useState('16:00');
  const [tplGrace, setTplGrace] = useState('15');
  const [tplEarly, setTplEarly] = useState('60');
  const [error, setError] = useState<string | null>(null);

  const { data: templates = [] } = useQuery({
    queryKey: ['shift_templates'],
    queryFn: shiftService.listTemplates,
  });

  const { data: shifts = [], isLoading } = useQuery({
    queryKey: ['scheduled_shifts'],
    queryFn: shiftService.listScheduledShifts,
  });

  const { data: employees = [] } = useQuery({
    queryKey: ['employees'],
    queryFn: employeeService.listEmployees,
  });

  const { data: departments = [] } = useQuery({
    queryKey: ['departments'],
    queryFn: departmentService.listDepartments,
  });

  const assignMutation = useMutation({
    mutationFn: () => shiftService.assignShift(employeeId, templateId, workDate),
    onSuccess: () => {
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['scheduled_shifts'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to assign shift.'),
  });

  const createTplMutation = useMutation({
    mutationFn: () =>
      shiftService.createTemplate(profile!.company_id, {
        name: tplName,
        start_time: tplStart,
        end_time: tplEnd,
        grace_minutes: Number(tplGrace),
        early_checkin_minutes: Number(tplEarly),
      }),
    onSuccess: () => {
      setShowTplForm(false);
      setTplName('');
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['shift_templates'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to create template.'),
  });

  const toggleTplMutation = useMutation({
    mutationFn: ({ id, isActive }: { id: string; isActive: boolean }) =>
      shiftService.toggleTemplateActive(id, isActive),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['shift_templates'] }),
  });

  const bulkAssignMutation = useMutation({
    mutationFn: () => {
      const targetEmployees = employees
        .filter((e) => e.is_active && (!bulkDeptId || e.department_id === bulkDeptId))
        .map((e) => e.id);
      const dates: string[] = [];
      const start = new Date(`${bulkStartDate}T00:00:00`);
      const total = Number(bulkDays);
      for (let i = 0; i < total; i += 1) {
        const d = new Date(start);
        d.setDate(start.getDate() + i);
        const day = d.getDay();
        if (skipWeekends && (day === 0 || day === 6)) continue;
        dates.push(d.toISOString().slice(0, 10));
      }
      return shiftService.bulkAssignShifts(targetEmployees, bulkTplId, dates);
    },
    onSuccess: ({ succeeded, failed }) => {
      setError(null);
      setBulkResult(`Assigned ${succeeded} shifts (${failed} skipped/failed).`);
      queryClient.invalidateQueries({ queryKey: ['scheduled_shifts'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Bulk assign failed.'),
  });

  const handleAssign = (e: FormEvent) => {
    e.preventDefault();
    if (!employeeId || !templateId) return;
    assignMutation.mutate();
  };

  return (
    <div className="max-w-5xl space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-2xl font-semibold text-slate-900">Shift Management</h2>
          <p className="text-sm text-slate-600 mt-1">Shift templates and employee schedules.</p>
        </div>
        {isAdmin && (
          <div className="flex gap-2">
            <button
              type="button"
              onClick={() => setShowBulkForm((v) => !v)}
              className="px-3 py-2 rounded-lg border border-slate-300 bg-white text-sm font-medium text-slate-700"
            >
              {showBulkForm ? 'Close Bulk Assign' : '+ Bulk Weekly Assign'}
            </button>
            <button
              type="button"
              onClick={() => setShowTplForm((v) => !v)}
              className="px-3 py-2 rounded-lg border border-slate-300 bg-white text-sm font-medium text-slate-700"
            >
              {showTplForm ? 'Close Template Form' : '+ New Shift Template'}
            </button>
          </div>
        )}
      </div>

      {showBulkForm && isAdmin && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (!bulkTplId) return;
            setBulkResult(null);
            bulkAssignMutation.mutate();
          }}
          className="bg-white border border-slate-200 rounded-xl p-4 space-y-3"
        >
          <div className="flex flex-wrap gap-3 items-end">
            <div className="min-w-44">
              <label className="block text-xs text-slate-500 mb-1">Department</label>
              <select
                value={bulkDeptId}
                onChange={(e) => setBulkDeptId(e.target.value)}
                className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
              >
                <option value="">All Active Employees</option>
                {departments.map((d) => (
                  <option key={d.id} value={d.id}>{d.name}</option>
                ))}
              </select>
            </div>
            <div className="min-w-40">
              <label className="block text-xs text-slate-500 mb-1">Shift</label>
              <select
                required
                value={bulkTplId}
                onChange={(e) => setBulkTplId(e.target.value)}
                className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
              >
                <option value="">Select shift...</option>
                {templates.filter((t) => t.is_active).map((t) => (
                  <option key={t.id} value={t.id}>{t.name}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-xs text-slate-500 mb-1">Start Date</label>
              <input
                type="date"
                required
                value={bulkStartDate}
                onChange={(e) => setBulkStartDate(e.target.value)}
                className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
              />
            </div>
            <div>
              <label className="block text-xs text-slate-500 mb-1">Duration</label>
              <select
                value={bulkDays}
                onChange={(e) => setBulkDays(e.target.value)}
                className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
              >
                <option value="5">5 days</option>
                <option value="7">7 days</option>
                <option value="14">14 days</option>
              </select>
            </div>
            <label className="flex items-center gap-2 text-sm text-slate-700 pb-2">
              <input
                type="checkbox"
                checked={skipWeekends}
                onChange={(e) => setSkipWeekends(e.target.checked)}
              />
              Skip Sat &amp; Sun
            </label>
            <button
              type="submit"
              disabled={bulkAssignMutation.isPending}
              className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium disabled:opacity-50"
            >
              {bulkAssignMutation.isPending ? 'Assigning...' : 'Generate Shifts'}
            </button>
          </div>
          {bulkResult && (
            <p className="text-xs text-emerald-700 bg-emerald-50 border border-emerald-200 rounded-lg px-3 py-2">
              {bulkResult}
            </p>
          )}
        </form>
      )}

      {showTplForm && isAdmin && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            createTplMutation.mutate();
          }}
          className="bg-white border border-slate-200 rounded-xl p-4 flex flex-wrap gap-3 items-end"
        >
          <input type="text" required placeholder="Template Name" value={tplName} onChange={(e) => setTplName(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <input type="time" required value={tplStart} onChange={(e) => setTplStart(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <input type="time" required value={tplEnd} onChange={(e) => setTplEnd(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <input type="number" min={0} placeholder="Grace (m)" value={tplGrace} onChange={(e) => setTplGrace(e.target.value)} className="w-24 px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <input type="number" min={0} placeholder="Early (m)" value={tplEarly} onChange={(e) => setTplEarly(e.target.value)} className="w-24 px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <button type="submit" disabled={createTplMutation.isPending} className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium">
            Save Template
          </button>
        </form>
      )}

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
        {templates.map((t) => (
          <div key={t.id} className="bg-white border border-slate-200 rounded-xl p-4">
            <div className="flex items-center justify-between">
              <span className="font-medium text-slate-900">{t.name}</span>
              {t.is_overnight && (
                <span className="text-xs px-2 py-0.5 rounded-full bg-indigo-50 text-indigo-700">Overnight</span>
              )}
            </div>
            <p className="text-sm text-slate-600 mt-1">
              {t.start_time.slice(0, 5)} – {t.end_time.slice(0, 5)}
            </p>
            <p className="text-xs text-slate-400 mt-1">Grace: {t.grace_minutes}m • Early: {t.early_checkin_minutes}m</p>
            {isAdmin && (
              <button
                type="button"
                onClick={() => toggleTplMutation.mutate({ id: t.id, isActive: !t.is_active })}
                className="mt-2 text-xs underline text-slate-600"
              >
                {t.is_active ? 'Active (Deactivate)' : 'Inactive (Activate)'}
              </button>
            )}
          </div>
        ))}
      </div>

      {isAdmin && (
        <form onSubmit={handleAssign} className="bg-white border border-slate-200 rounded-xl p-4 flex flex-wrap gap-3 items-end">
          <div className="flex-1 min-w-44">
            <label className="block text-xs text-slate-500 mb-1">Employee</label>
            <select
              required
              value={employeeId}
              onChange={(e) => setEmployeeId(e.target.value)}
              className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
            >
              <option value="">Select employee...</option>
              {employees.filter((e) => e.is_active).map((e) => (
                <option key={e.id} value={e.id}>{e.full_name} ({e.employee_code})</option>
              ))}
            </select>
          </div>
          <div className="flex-1 min-w-40">
            <label className="block text-xs text-slate-500 mb-1">Shift</label>
            <select
              required
              value={templateId}
              onChange={(e) => setTemplateId(e.target.value)}
              className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
            >
              <option value="">Select shift...</option>
              {templates.map((t) => (
                <option key={t.id} value={t.id}>{t.name}</option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-xs text-slate-500 mb-1">Work Date</label>
            <input
              type="date"
              required
              value={workDate}
              onChange={(e) => setWorkDate(e.target.value)}
              className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
            />
          </div>
          <button
            type="submit"
            disabled={assignMutation.isPending}
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium hover:bg-slate-800 disabled:opacity-50"
          >
            <CalendarPlus className="w-4 h-4" />
            Assign
          </button>
        </form>
      )}

      <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
        {isLoading ? (
          <p className="p-5 text-sm text-slate-500">Loading schedules...</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
              <tr>
                <th className="px-4 py-3 font-medium">Date</th>
                <th className="px-4 py-3 font-medium">Employee</th>
                <th className="px-4 py-3 font-medium">Shift</th>
                <th className="px-4 py-3 font-medium">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {shifts.map((s) => (
                <tr key={s.id}>
                  <td className="px-4 py-3 font-mono text-xs">{s.work_date}</td>
                  <td className="px-4 py-3 font-medium text-slate-900">{s.employee_name}</td>
                  <td className="px-4 py-3 text-slate-600">{s.shift_name}</td>
                  <td className="px-4 py-3">
                    <span className="px-2 py-0.5 rounded-full text-xs bg-slate-100 text-slate-700">{s.status}</span>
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
