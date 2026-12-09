import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { UserPlus } from 'lucide-react';
import { employeeService } from '../services/employeeService';
import { departmentService } from '../services/departmentService';
import { useAuth } from '../hooks/useAuth';
import type { EmployeeProfile, UserRole } from '../types/models';

export function EmployeesPage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const [showForm, setShowForm] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [employeeCode, setEmployeeCode] = useState('');
  const [departmentId, setDepartmentId] = useState('');
  const [role, setRole] = useState<UserRole>('employee');
  const [editing, setEditing] = useState<EmployeeProfile | null>(null);
  const [editName, setEditName] = useState('');
  const [editDeptId, setEditDeptId] = useState('');
  const [editQuota, setEditQuota] = useState('12');
  const [editRole, setEditRole] = useState<UserRole>('employee');

  const { data: employees = [], isLoading } = useQuery({
    queryKey: ['employees'],
    queryFn: employeeService.listEmployees,
  });

  const { data: departments = [] } = useQuery({
    queryKey: ['departments'],
    queryFn: departmentService.listDepartments,
  });

  const createMutation = useMutation({
    mutationFn: () =>
      employeeService.createEmployee({
        email,
        password,
        full_name: fullName,
        employee_code: employeeCode,
        department_id: departmentId || null,
        role,
        annual_leave_quota: 12,
      }),
    onSuccess: () => {
      setShowForm(false);
      setFullName('');
      setEmail('');
      setPassword('');
      setEmployeeCode('');
      setDepartmentId('');
      setRole('employee');
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['employees'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to create employee.'),
  });

  const toggleActiveMutation = useMutation({
    mutationFn: ({ id, isActive }: { id: string; isActive: boolean }) =>
      employeeService.setEmployeeActive(id, isActive, 'Updated from Admin Web'),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['employees'] }),
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to update status.'),
  });

  const updateEmployeeMutation = useMutation({
    mutationFn: async () => {
      if (!editing) return;
      await employeeService.updateEmployee(editing.id, {
        full_name: editName,
        department_id: editDeptId || null,
        annual_leave_quota: Number(editQuota),
      });
      if (editRole !== editing.role && editing.id !== profile?.id) {
        await employeeService.updateEmployeeRole(editing.id, editRole, 'Updated from Admin Web');
      }
    },
    onSuccess: () => {
      setEditing(null);
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['employees'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to update employee.'),
  });

  const startEdit = (emp: EmployeeProfile) => {
    setEditing(emp);
    setEditName(emp.full_name);
    setEditDeptId(emp.department_id ?? '');
    setEditQuota(String(emp.annual_leave_quota));
    setEditRole(emp.role);
  };

  const handleCreate = (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    createMutation.mutate();
  };

  return (
    <div className="max-w-5xl space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-2xl font-semibold text-slate-900">Employees</h2>
          <p className="text-sm text-slate-600 mt-1">Manage employee accounts, roles, and status.</p>
        </div>
        {isAdmin && (
          <button
            type="button"
            onClick={() => setShowForm((v) => !v)}
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium hover:bg-slate-800"
          >
            <UserPlus className="w-4 h-4" />
            {showForm ? 'Close' : 'Add Employee'}
          </button>
        )}
      </div>

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      {showForm && isAdmin && (
        <form onSubmit={handleCreate} className="bg-white border border-slate-200 rounded-xl p-5 grid grid-cols-1 md:grid-cols-2 gap-4">
          <input
            type="text"
            required
            placeholder="Full Name"
            value={fullName}
            onChange={(e) => setFullName(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
          />
          <input
            type="text"
            required
            placeholder="Employee Code (e.g. EMP-006)"
            value={employeeCode}
            onChange={(e) => setEmployeeCode(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
          />
          <input
            type="email"
            required
            placeholder="Email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
          />
          <input
            type="password"
            required
            minLength={8}
            placeholder="Temporary Password (min 8 chars)"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm"
          />
          <select
            value={departmentId}
            onChange={(e) => setDepartmentId(e.target.value)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
          >
            <option value="">No Department</option>
            {departments.map((d) => (
              <option key={d.id} value={d.id}>{d.name}</option>
            ))}
          </select>
          <select
            value={role}
            onChange={(e) => setRole(e.target.value as UserRole)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white"
          >
            <option value="employee">Employee</option>
            <option value="supervisor">Supervisor</option>
            <option value="hr_admin">HR Admin</option>
            {profile?.role === 'super_admin' && <option value="super_admin">Super Admin</option>}
          </select>
          <div className="md:col-span-2 flex justify-end">
            <button
              type="submit"
              disabled={createMutation.isPending}
              className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium hover:bg-slate-800 disabled:opacity-50"
            >
              {createMutation.isPending ? 'Creating...' : 'Create Employee'}
            </button>
          </div>
        </form>
      )}

      <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
        {isLoading ? (
          <p className="p-5 text-sm text-slate-500">Loading employees...</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
              <tr>
                <th className="px-4 py-3 font-medium">Code</th>
                <th className="px-4 py-3 font-medium">Name</th>
                <th className="px-4 py-3 font-medium">Department</th>
                <th className="px-4 py-3 font-medium">Role</th>
                <th className="px-4 py-3 font-medium">Status</th>
                {isAdmin && <th className="px-4 py-3 font-medium text-right">Action</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {employees.map((emp) => (
                <tr key={emp.id}>
                  <td className="px-4 py-3 font-mono text-xs text-slate-700">{emp.employee_code}</td>
                  <td className="px-4 py-3">
                    <div className="font-medium text-slate-900">{emp.full_name}</div>
                    <div className="text-xs text-slate-500">{emp.email}</div>
                  </td>
                  <td className="px-4 py-3 text-slate-600">{emp.department_name ?? '-'}</td>
                  <td className="px-4 py-3">
                    <span className="px-2 py-0.5 rounded-full text-xs bg-slate-100 text-slate-700">
                      {emp.role}
                    </span>
                  </td>
                  <td className="px-4 py-3">
                    <span
                      className={`px-2 py-0.5 rounded-full text-xs ${
                        emp.is_active ? 'bg-emerald-50 text-emerald-700' : 'bg-red-50 text-red-700'
                      }`}
                    >
                      {emp.is_active ? 'Active' : 'Inactive'}
                    </span>
                  </td>
                  {isAdmin && (
                    <td className="px-4 py-3 text-right space-x-3">
                      <button
                        type="button"
                        onClick={() => startEdit(emp)}
                        className="text-xs font-medium text-slate-700 hover:text-slate-900 underline"
                      >
                        Edit
                      </button>
                      {emp.id !== profile?.id && (
                        <button
                          type="button"
                          onClick={() =>
                            toggleActiveMutation.mutate({ id: emp.id, isActive: !emp.is_active })
                          }
                          className="text-xs font-medium text-slate-700 hover:text-slate-900 underline"
                        >
                          {emp.is_active ? 'Deactivate' : 'Activate'}
                        </button>
                      )}
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {editing && isAdmin && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            updateEmployeeMutation.mutate();
          }}
          className="bg-white border border-slate-200 rounded-xl p-5 grid grid-cols-1 md:grid-cols-2 gap-4"
        >
          <div className="md:col-span-2 flex items-center justify-between">
            <h3 className="font-semibold text-slate-900">Edit {editing.full_name} ({editing.employee_code})</h3>
            <button type="button" onClick={() => setEditing(null)} className="text-xs text-slate-500 underline">Cancel</button>
          </div>
          <input type="text" required value={editName} onChange={(e) => setEditName(e.target.value)} placeholder="Full Name" className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <input type="number" min={0} required value={editQuota} onChange={(e) => setEditQuota(e.target.value)} placeholder="Annual Leave Quota" className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
          <select value={editDeptId} onChange={(e) => setEditDeptId(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white">
            <option value="">No Department</option>
            {departments.map((d) => (
              <option key={d.id} value={d.id}>{d.name}</option>
            ))}
          </select>
          <select
            value={editRole}
            disabled={editing.id === profile?.id}
            onChange={(e) => setEditRole(e.target.value as UserRole)}
            className="px-3 py-2 border border-slate-300 rounded-lg text-sm bg-white disabled:opacity-50"
          >
            <option value="employee">Employee</option>
            <option value="supervisor">Supervisor</option>
            <option value="hr_admin">HR Admin</option>
            {(profile?.role === 'super_admin' || editing.role === 'super_admin') && (
              <option value="super_admin">Super Admin</option>
            )}
          </select>
          <div className="md:col-span-2 flex justify-end">
            <button type="submit" disabled={updateEmployeeMutation.isPending} className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium">
              {updateEmployeeMutation.isPending ? 'Saving...' : 'Save Changes'}
            </button>
          </div>
        </form>
      )}
    </div>
  );
}
