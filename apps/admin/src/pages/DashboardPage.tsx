import { useQuery } from '@tanstack/react-query';
import { Users, CheckCircle2, Clock, AlertTriangle, FileCheck2 } from 'lucide-react';
import { useAuth } from '../hooks/useAuth';
import { employeeService } from '../services/employeeService';
import { attendanceService } from '../services/attendanceService';
import { hrService } from '../services/hrService';
import { companyService } from '../services/companyService';

export function DashboardPage() {
  const { profile } = useAuth();
  const today = new Date().toISOString().slice(0, 10);

  const { data: employees = [] } = useQuery({ queryKey: ['employees'], queryFn: employeeService.listEmployees });
  const { data: sessions = [] } = useQuery({ queryKey: ['attendance_sessions'], queryFn: attendanceService.listSessions });
  const { data: leaves = [] } = useQuery({ queryKey: ['leave_requests'], queryFn: hrService.listLeaveRequests });
  const { data: overtimes = [] } = useQuery({ queryKey: ['overtime_requests'], queryFn: hrService.listOvertimeRequests });
  const { data: company } = useQuery({ queryKey: ['company'], queryFn: companyService.getMyCompany });

  const todaySessions = sessions.filter((s) => s.work_date === today);
  const presentToday = todaySessions.filter((s) => s.status === 'present').length;
  const lateToday = todaySessions.filter((s) => s.status === 'late').length;
  const needsReviewCount = sessions.filter((s) => s.needs_review).length;
  const pendingApprovals =
    leaves.filter((l) => l.status === 'pending').length +
    overtimes.filter((o) => o.status === 'pending').length;

  return (
    <div className="max-w-5xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Dashboard</h2>
        <p className="text-sm text-slate-600 mt-1">
          Welcome, {profile?.full_name} ({profile?.company_name}) — {today}
        </p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4">
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex items-center gap-3">
          <Users className="w-5 h-5 text-slate-700" />
          <div>
            <p className="text-xs text-slate-500">Active Employees</p>
            <p className="text-xl font-semibold text-slate-900">{employees.filter((e) => e.is_active).length}</p>
          </div>
        </div>
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex items-center gap-3">
          <CheckCircle2 className="w-5 h-5 text-emerald-600" />
          <div>
            <p className="text-xs text-slate-500">Present Today</p>
            <p className="text-xl font-semibold text-slate-900">{presentToday}</p>
          </div>
        </div>
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex items-center gap-3">
          <Clock className="w-5 h-5 text-orange-600" />
          <div>
            <p className="text-xs text-slate-500">Late Today</p>
            <p className="text-xl font-semibold text-slate-900">{lateToday}</p>
          </div>
        </div>
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex items-center gap-3">
          <AlertTriangle className="w-5 h-5 text-amber-600" />
          <div>
            <p className="text-xs text-slate-500">Needs Review</p>
            <p className="text-xl font-semibold text-slate-900">{needsReviewCount}</p>
          </div>
        </div>
        <div className="bg-white border border-slate-200 rounded-xl p-4 flex items-center gap-3">
          <FileCheck2 className="w-5 h-5 text-indigo-600" />
          <div>
            <p className="text-xs text-slate-500">Pending Approvals</p>
            <p className="text-xl font-semibold text-slate-900">{pendingApprovals}</p>
          </div>
        </div>
      </div>

      {company && (
        <div className="bg-white border border-slate-200 rounded-xl p-5">
          <h3 className="text-sm font-semibold text-slate-900">Office Geofence Configuration</h3>
          <p className="text-sm text-slate-600 mt-1">
            Coordinates: {company.office_latitude}, {company.office_longitude} • Radius: {company.office_radius_meters}m • Max GPS Accuracy: {company.max_gps_accuracy_meters}m • Timezone: {company.timezone}
          </p>
        </div>
      )}
    </div>
  );
}
