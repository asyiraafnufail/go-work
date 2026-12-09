import { CheckCircle2, AlertCircle } from 'lucide-react';
import { isSupabaseConfigured } from '../services/supabase';

export function DashboardPage() {
  return (
    <div className="max-w-3xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Phase 0 — Project Foundation</h2>
        <p className="text-sm text-slate-600 mt-1">
          Admin Web (React + TypeScript + Vite + Tailwind CSS + TanStack Query) is running.
        </p>
      </div>

      <div className="bg-white border border-slate-200 rounded-xl p-5 flex items-start gap-3.5">
        {isSupabaseConfigured ? (
          <CheckCircle2 className="w-5 h-5 text-emerald-600 mt-0.5 shrink-0" />
        ) : (
          <AlertCircle className="w-5 h-5 text-amber-500 mt-0.5 shrink-0" />
        )}
        <div>
          <h3 className="text-sm font-medium text-slate-900">
            {isSupabaseConfigured
              ? 'Supabase Cloud Dev Connected'
              : 'Supabase Dev Credentials Not Configured Yet'}
          </h3>
          <p className="text-sm text-slate-600 mt-1">
            {isSupabaseConfigured
              ? 'Environment variables are configured and ready for Phase 1.'
              : 'Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in apps/admin/.env before Phase 1.'}
          </p>
        </div>
      </div>
    </div>
  );
}
