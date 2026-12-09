import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Download } from 'lucide-react';
import { reportService } from '../services/reportService';
import { employeeService } from '../services/employeeService';

type ReportTab = 'daily' | 'monthly' | 'late' | 'absent' | 'overtime';

export function ReportsPage() {
  const now = new Date();
  const [tab, setTab] = useState<ReportTab>('daily');
  const [from, setFrom] = useState(() => new Date(now.getFullYear(), now.getMonth(), 1).toISOString().slice(0, 10));
  const [to, setTo] = useState(() => now.toISOString().slice(0, 10));
  const [employeeId, setEmployeeId] = useState('');
  const [year, setYear] = useState(now.getFullYear());
  const [month, setMonth] = useState(now.getMonth() + 1);

  const { data: employees = [] } = useQuery({
    queryKey: ['employees'],
    queryFn: employeeService.listEmployees,
  });

  const { data: reportData, isLoading: loadingReport } = useQuery({
    queryKey: ['attendance_report', from, to, employeeId],
    queryFn: () => reportService.getAttendanceReport(from, to, employeeId || undefined),
    enabled: tab !== 'monthly',
  });

  const { data: monthlyRows = [], isLoading: loadingMonthly } = useQuery({
    queryKey: ['monthly_summary', year, month],
    queryFn: () => reportService.getMonthlySummary(year, month),
    enabled: tab === 'monthly',
  });

  const allRows = reportData?.rows ?? [];
  const filteredRows =
    tab === 'late'
      ? allRows.filter((r) => r.late_minutes > 0 || r.effective_status === 'late')
      : tab === 'absent'
      ? allRows.filter((r) => r.effective_status === 'absent')
      : tab === 'overtime'
      ? allRows.filter((r) => r.overtime_minutes > 0)
      : allRows;

  const handleExport = () => {
    if (tab === 'monthly') {
      reportService.downloadCsv(
        `monthly-summary-${year}-${String(month).padStart(2, '0')}.csv`,
        ['Code', 'Name', 'Department', 'Shifts', 'Present', 'Late', 'Absent', 'On Leave', 'Needs Review', 'Late (m)', 'Early (m)', 'Overtime (m)'],
        monthlyRows.map((m) => [
          m.employee_code,
          m.full_name,
          m.department_name,
          m.total_shifts,
          m.present_days,
          m.late_days,
          m.absent_days,
          m.on_leave_days,
          m.needs_review_days,
          m.total_late_minutes,
          m.total_early_leave_minutes,
          m.total_overtime_minutes,
        ])
      );
      return;
    }

    reportService.downloadCsv(
      `attendance-${tab}-${from}-to-${to}.csv`,
      ['Date', 'Code', 'Name', 'Department', 'Shift', 'Check In', 'Check Out', 'Late (m)', 'Early (m)', 'Overtime (m)', 'Status'],
      filteredRows.map((r) => [
        r.work_date,
        r.employee_code,
        r.full_name,
        r.department_name,
        r.shift_name,
        r.check_in_local,
        r.check_out_local,
        r.late_minutes,
        r.early_leave_minutes,
        r.overtime_minutes,
        r.effective_status,
      ])
    );
  };

  const tabBtn = (id: ReportTab, label: string) => (
    <button
      key={id}
      type="button"
      onClick={() => setTab(id)}
      className={`px-3 py-1.5 rounded-lg text-sm font-medium ${
        tab === id ? 'bg-slate-900 text-white' : 'bg-white border border-slate-200 text-slate-700'
      }`}
    >
      {label}
    </button>
  );

  return (
    <div className="max-w-6xl space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-2xl font-semibold text-slate-900">Reports &amp; Export</h2>
          <p className="text-sm text-slate-600 mt-1">
            Timezone: {reportData?.timezone ?? 'Asia/Jakarta'}
          </p>
        </div>
        <button
          type="button"
          onClick={handleExport}
          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium hover:bg-slate-800"
        >
          <Download className="w-4 h-4" />
          Export CSV (Excel)
        </button>
      </div>

      <div className="flex flex-wrap gap-2">
        {tabBtn('daily', 'Daily / Employee')}
        {tabBtn('monthly', 'Monthly Summary')}
        {tabBtn('late', 'Late')}
        {tabBtn('absent', 'Absence')}
        {tabBtn('overtime', 'Overtime')}
      </div>

      {tab === 'monthly' ? (
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-wrap gap-3 items-end">
          <div>
            <label className="block text-xs text-slate-500 mb-1">Year</label>
            <input type="number" value={year} onChange={(e) => setYear(Number(e.target.value))} className="w-28 px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          </div>
          <div>
            <label className="block text-xs text-slate-500 mb-1">Month</label>
            <select value={month} onChange={(e) => setMonth(Number(e.target.value))} className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white">
              {Array.from({ length: 12 }, (_, i) => i + 1).map((m) => (
                <option key={m} value={m}>{m}</option>
              ))}
            </select>
          </div>
        </div>
      ) : (
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-wrap gap-3 items-end">
          <div>
            <label className="block text-xs text-slate-500 mb-1">From</label>
            <input type="date" value={from} onChange={(e) => setFrom(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          </div>
          <div>
            <label className="block text-xs text-slate-500 mb-1">To</label>
            <input type="date" value={to} onChange={(e) => setTo(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          </div>
          <div className="flex-1 min-w-44">
            <label className="block text-xs text-slate-500 mb-1">Employee</label>
            <select value={employeeId} onChange={(e) => setEmployeeId(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white">
              <option value="">All Employees</option>
              {employees.map((e) => (
                <option key={e.id} value={e.id}>{e.full_name} ({e.employee_code})</option>
              ))}
            </select>
          </div>
        </div>
      )}

      {tab === 'monthly' ? (
        <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
          {loadingMonthly ? (
            <p className="p-5 text-sm text-slate-500">Loading monthly summary...</p>
          ) : (
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-3 font-medium">Employee</th>
                  <th className="px-4 py-3 font-medium">Dept</th>
                  <th className="px-4 py-3 font-medium">Shifts</th>
                  <th className="px-4 py-3 font-medium">Present</th>
                  <th className="px-4 py-3 font-medium">Late</th>
                  <th className="px-4 py-3 font-medium">Absent</th>
                  <th className="px-4 py-3 font-medium">Leave</th>
                  <th className="px-4 py-3 font-medium">OT (m)</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {monthlyRows.map((m) => (
                  <tr key={m.employee_id}>
                    <td className="px-4 py-3 font-medium text-slate-900">{m.full_name} ({m.employee_code})</td>
                    <td className="px-4 py-3 text-slate-600">{m.department_name}</td>
                    <td className="px-4 py-3">{m.total_shifts}</td>
                    <td className="px-4 py-3 text-emerald-700">{m.present_days}</td>
                    <td className="px-4 py-3 text-orange-700">{m.late_days}</td>
                    <td className="px-4 py-3 text-red-700">{m.absent_days}</td>
                    <td className="px-4 py-3">{m.on_leave_days}</td>
                    <td className="px-4 py-3">{m.total_overtime_minutes}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      ) : (
        <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
          {loadingReport ? (
            <p className="p-5 text-sm text-slate-500">Loading report...</p>
          ) : filteredRows.length === 0 ? (
            <p className="p-5 text-sm text-slate-500">No records found for this filter.</p>
          ) : (
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-3 font-medium">Date</th>
                  <th className="px-4 py-3 font-medium">Employee</th>
                  <th className="px-4 py-3 font-medium">Shift</th>
                  <th className="px-4 py-3 font-medium">Check In</th>
                  <th className="px-4 py-3 font-medium">Check Out</th>
                  <th className="px-4 py-3 font-medium">Late</th>
                  <th className="px-4 py-3 font-medium">OT</th>
                  <th className="px-4 py-3 font-medium">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {filteredRows.map((r) => (
                  <tr key={r.shift_id}>
                    <td className="px-4 py-3 font-mono text-xs">{r.work_date}</td>
                    <td className="px-4 py-3 font-medium text-slate-900">{r.full_name}</td>
                    <td className="px-4 py-3 text-slate-600">{r.shift_name}</td>
                    <td className="px-4 py-3 font-mono text-xs">{r.check_in_local ?? '-'}</td>
                    <td className="px-4 py-3 font-mono text-xs">{r.check_out_local ?? '-'}</td>
                    <td className="px-4 py-3">{r.late_minutes}m</td>
                    <td className="px-4 py-3">{r.overtime_minutes}m</td>
                    <td className="px-4 py-3">
                      <span className="px-2 py-0.5 rounded-full text-xs bg-slate-100 text-slate-700">{r.effective_status}</span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}
    </div>
  );
}
