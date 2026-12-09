import { useState } from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import {
  LayoutDashboard,
  Users,
  Building2,
  CalendarClock,
  ClipboardCheck,
  FileCheck2,
  ShieldCheck,
  BarChart3,
  ScrollText,
  Settings,
  LogOut,
  Menu,
  X,
} from 'lucide-react';
import { useAuth } from '../hooks/useAuth';

export function AdminLayout() {
  const { profile, signOut } = useAuth();
  const [mobileOpen, setMobileOpen] = useState(false);

  const linkClass = ({ isActive }: { isActive: boolean }) =>
    `flex items-center gap-2.5 px-3 py-2 rounded-lg font-medium transition-colors ${
      isActive ? 'bg-slate-900 text-white' : 'text-slate-600 hover:bg-slate-100'
    }`;

  const navLinks = (
    <nav className="flex flex-col gap-1 text-sm" onClick={() => setMobileOpen(false)}>
      <NavLink to="/" end className={linkClass}>
        <LayoutDashboard className="w-4 h-4" />
        Dashboard
      </NavLink>
      <NavLink to="/employees" className={linkClass}>
        <Users className="w-4 h-4" />
        Employees
      </NavLink>
      <NavLink to="/departments" className={linkClass}>
        <Building2 className="w-4 h-4" />
        Departments
      </NavLink>
      <NavLink to="/shifts" className={linkClass}>
        <CalendarClock className="w-4 h-4" />
        Shifts
      </NavLink>
      <NavLink to="/attendance" className={linkClass}>
        <ClipboardCheck className="w-4 h-4" />
        Attendance
      </NavLink>
      <NavLink to="/requests" className={linkClass}>
        <FileCheck2 className="w-4 h-4" />
        HR Requests
      </NavLink>
      <NavLink to="/security" className={linkClass}>
        <ShieldCheck className="w-4 h-4" />
        Security &amp; QR
      </NavLink>
      <NavLink to="/reports" className={linkClass}>
        <BarChart3 className="w-4 h-4" />
        Reports
      </NavLink>
      <NavLink to="/audit-logs" className={linkClass}>
        <ScrollText className="w-4 h-4" />
        Audit Logs
      </NavLink>
      <NavLink to="/settings" className={linkClass}>
        <Settings className="w-4 h-4" />
        Settings
      </NavLink>
    </nav>
  );

  return (
    <div className="min-h-screen flex flex-col md:flex-row bg-slate-50">
      <header className="md:hidden bg-white border-b border-slate-200 px-4 py-3 flex items-center justify-between">
        <div>
          <h1 className="text-base font-semibold text-slate-900">Go-Work Admin</h1>
          <p className="text-xs text-slate-500">{profile?.company_name ?? 'Attendance & HR'}</p>
        </div>
        <button
          type="button"
          onClick={() => setMobileOpen((v) => !v)}
          className="p-2 rounded-lg text-slate-700 hover:bg-slate-100"
          aria-label="Toggle menu"
        >
          {mobileOpen ? <X className="w-5 h-5" /> : <Menu className="w-5 h-5" />}
        </button>
      </header>

      {mobileOpen && (
        <div className="md:hidden bg-white border-b border-slate-200 p-4 space-y-4">
          {navLinks}
          <button
            type="button"
            onClick={() => signOut()}
            className="w-full flex items-center gap-2 px-3 py-2 rounded-lg text-sm text-slate-600 hover:bg-slate-100"
          >
            <LogOut className="w-4 h-4" />
            Sign Out
          </button>
        </div>
      )}

      <aside className="w-60 bg-white border-r border-slate-200 p-4 hidden md:flex flex-col justify-between">
        <div className="space-y-6">
          <div className="px-2">
            <h1 className="text-lg font-semibold text-slate-900">Go-Work Admin</h1>
            <p className="text-xs text-slate-500">{profile?.company_name ?? 'Attendance & HR'}</p>
          </div>
          {navLinks}
        </div>

        <div className="border-t border-slate-200 pt-4 space-y-3">
          {profile && (
            <div className="px-2">
              <p className="text-sm font-medium text-slate-900 truncate">{profile.full_name}</p>
              <p className="text-xs text-slate-500">{profile.role}</p>
            </div>
          )}
          <button
            type="button"
            onClick={() => signOut()}
            className="w-full flex items-center gap-2 px-3 py-2 rounded-lg text-sm text-slate-600 hover:bg-slate-100"
          >
            <LogOut className="w-4 h-4" />
            Sign Out
          </button>
        </div>
      </aside>

      <main className="flex-1 p-6 md:p-8">
        <Outlet />
      </main>
    </div>
  );
}
