# Employee Attendance & HR Management System

Monorepo for the Employee Attendance & HR Management System (Android, iOS, Web Admin, Supabase Backend) targeting Rp0/month infrastructure cost on Free Tier.

## Repository Structure

- `apps/mobile/` — Employee Mobile App (Flutter / Dart, `flutter_riverpod`, `go_router`, `supabase_flutter`)
- `apps/admin/` — HR / Admin Web Dashboard (React + TypeScript + Vite + Tailwind CSS + TanStack Query)
- `supabase/` — PostgreSQL migrations, Edge Functions, and dev seed data (managed via Supabase CLI, no Docker required)
- `docs/` — Project documentation (architecture, schema, security, API, testing, deployment)
- `scripts/` — Operational & backup scripts

## Development Workflow (No Docker)

Backend development uses a dedicated **Supabase Cloud Dev project** (Free Tier) instead of local Docker containers:

```bash
# 1. Link Supabase CLI to your Cloud Dev project
npx supabase login
npx supabase link --project-ref <your-dev-project-ref>

# 2. Push database migrations
npx supabase db push

# 3. Deploy Edge Functions (without Docker)
npx supabase functions deploy <function-name> --use-api
```

## Running Applications

### Admin Web (`apps/admin`)
```bash
cd apps/admin
cp .env.example .env
npm install
npm run dev
```

### Mobile App (`apps/mobile`)
```bash
cd apps/mobile
flutter pub get
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```
