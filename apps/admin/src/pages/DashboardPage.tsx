import { useQuery } from '@tanstack/react-query';
import { Users, Building2 } from 'lucide-react';
import { useAuth } from '../hooks/useAuth';
import { employeeService } from '../services/employeeService';
import { departmentService } from '../services/departmentService';

export function DashboardPage() {
  const { profile } = useAuth();

  const { data: employees = [] } = useQuery({
    queryKey: ['employees'],
    queryFn: employeeService.listEmployees,
  });

  const { data: departments = [] } = useQuery({
    queryKey: ['departments'],
    queryFn: departmentService.listDepartments,
  });

  return (
    <div className="max-w-4xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Dashboard</h2>
        <p className="text-sm text-slate-600 mt-1">
          Welcome, {profile?.full_name} ({profile?.company_name}) — Timezone:{' '}
          {profile?.company_timezone ?? 'Asia/Jakarta'}
        </p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <div className="bg-white border border-slate-200 rounded-xl p-5 flex items-center gap-4">
          <div className="p-3 rounded-lg bg-slate-100 text-slate-700">
            <Users className="w-5 h-5" />
          </div>
          <div>
            <p className="text-xs text-slate-500">Visible Employees</p>
            <p className="text-2xl font-semibold text-slate-900">{employees.length}</p>
          </div>
        </div>

        <div className="bg-white border border-slate-200 rounded-xl p-5 flex items-center gap-4">
          <div className="p-3 rounded-lg bg-slate-100 text-slate-700">
            <Building2 className="w-5 h-5" />
          </div>
          <div>
            <p className="text-xs text-slate-500">Departments</p>
            <p className="text-2xl font-semibold text-slate-900">{departments.length}</p>
          </div>
        </div>
      </div>
    </div>
  );
}
