import { Outlet } from 'react-router-dom';
import { LayoutDashboard, Users, CalendarClock, ShieldCheck } from 'lucide-react';

export function AdminLayout() {
  return (
    <div className="min-h-screen flex bg-slate-50">
      <aside className="w-60 bg-white border-r border-slate-200 p-4 hidden md:flex flex-col gap-6">
        <div className="px-2">
          <h1 className="text-lg font-semibold text-slate-900">Go-Work Admin</h1>
          <p className="text-xs text-slate-500">Attendance &amp; HR</p>
        </div>
        <nav className="flex flex-col gap-1 text-sm">
          <span className="flex items-center gap-2.5 px-3 py-2 rounded-lg bg-slate-900 text-white font-medium">
            <LayoutDashboard className="w-4 h-4" />
            Dashboard
          </span>
          <span className="flex items-center gap-2.5 px-3 py-2 rounded-lg text-slate-400">
            <Users className="w-4 h-4" />
            Employees (Phase 1)
          </span>
          <span className="flex items-center gap-2.5 px-3 py-2 rounded-lg text-slate-400">
            <CalendarClock className="w-4 h-4" />
            Shifts (Phase 2)
          </span>
          <span className="flex items-center gap-2.5 px-3 py-2 rounded-lg text-slate-400">
            <ShieldCheck className="w-4 h-4" />
            Security (Phase 5)
          </span>
        </nav>
      </aside>

      <main className="flex-1 p-6 md:p-8">
        <Outlet />
      </main>
    </div>
  );
}
