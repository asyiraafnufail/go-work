import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus, Trash2 } from 'lucide-react';
import { departmentService } from '../services/departmentService';
import { useAuth } from '../hooks/useAuth';

export function DepartmentsPage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const [name, setName] = useState('');
  const [editingId, setEditingId] = useState<string | null>(null);
  const [editingName, setEditingName] = useState('');
  const [error, setError] = useState<string | null>(null);

  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const { data: departments = [], isLoading } = useQuery({
    queryKey: ['departments'],
    queryFn: departmentService.listDepartments,
  });

  const createMutation = useMutation({
    mutationFn: (deptName: string) => departmentService.createDepartment(profile!.company_id, deptName),
    onSuccess: () => {
      setName('');
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['departments'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to create department.'),
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) => departmentService.deleteDepartment(id),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['departments'] }),
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to delete department.'),
  });

  const updateMutation = useMutation({
    mutationFn: ({ id, newName }: { id: string; newName: string }) =>
      departmentService.updateDepartment(id, newName),
    onSuccess: () => {
      setEditingId(null);
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['departments'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to update department.'),
  });

  const handleCreate = (e: FormEvent) => {
    e.preventDefault();
    if (!name.trim() || !profile) return;
    createMutation.mutate(name);
  };

  return (
    <div className="max-w-3xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Departments</h2>
        <p className="text-sm text-slate-600 mt-1">Manage company departments.</p>
      </div>

      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      {isAdmin && (
        <form onSubmit={handleCreate} className="flex gap-2">
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="New department name..."
            className="flex-1 px-3 py-2 bg-white border border-slate-300 rounded-lg text-sm"
            required
          />
          <button
            type="submit"
            disabled={createMutation.isPending}
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium hover:bg-slate-800 disabled:opacity-50"
          >
            <Plus className="w-4 h-4" />
            Add
          </button>
        </form>
      )}

      <div className="bg-white border border-slate-200 rounded-xl overflow-hidden">
        {isLoading ? (
          <p className="p-5 text-sm text-slate-500">Loading departments...</p>
        ) : departments.length === 0 ? (
          <p className="p-5 text-sm text-slate-500">No departments found.</p>
        ) : (
          <ul className="divide-y divide-slate-200">
            {departments.map((dept) => (
              <li key={dept.id} className="px-5 py-3.5 flex items-center justify-between gap-3">
                {editingId === dept.id ? (
                  <div className="flex-1 flex items-center gap-2">
                    <input
                      type="text"
                      value={editingName}
                      onChange={(e) => setEditingName(e.target.value)}
                      className="flex-1 px-2.5 py-1.5 border border-slate-300 rounded-lg text-sm"
                    />
                    <button
                      type="button"
                      onClick={() => updateMutation.mutate({ id: dept.id, newName: editingName })}
                      className="text-xs font-medium text-emerald-700 underline"
                    >
                      Save
                    </button>
                    <button
                      type="button"
                      onClick={() => setEditingId(null)}
                      className="text-xs text-slate-500 underline"
                    >
                      Cancel
                    </button>
                  </div>
                ) : (
                  <>
                    <span className="text-sm font-medium text-slate-900">{dept.name}</span>
                    {isAdmin && (
                      <div className="flex items-center gap-2">
                        <button
                          type="button"
                          onClick={() => {
                            setEditingId(dept.id);
                            setEditingName(dept.name);
                          }}
                          className="text-xs font-medium text-slate-600 hover:text-slate-900 underline"
                        >
                          Edit
                        </button>
                        <button
                          type="button"
                          onClick={() => deleteMutation.mutate(dept.id)}
                          className="p-1.5 text-slate-400 hover:text-red-600 rounded-md"
                          title="Delete department"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    )}
                  </>
                )}
              </li>
            ))}
          </ul>
        )}
      </div>
    </div>
  );
}
