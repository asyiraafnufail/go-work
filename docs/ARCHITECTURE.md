# System Architecture

- **Monorepo**: `apps/mobile` (Flutter), `apps/admin` (React + TypeScript + Vite), `supabase/` (PostgreSQL + Auth + RLS + RPC + Edge Functions).
- **Mobile**: `flutter_riverpod` + `go_router` + `supabase_flutter`. Focus Android in Phases 0–6, iOS verification in Phase 7.
- **Admin Web**: Tailwind CSS + React Router + TanStack Query + Lucide icons.
- **Backend**: Supabase Cloud Dev (no Docker) -> Supabase Cloud Prod. All critical validations, timestamps, and transactions run server-side.
