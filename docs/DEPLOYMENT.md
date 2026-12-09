# Deployment & Operations

- **Infrastructure Target**: Rp0/month (Supabase Free Tier + free static hosting for Admin Web).
- **Workflow (No Docker)**:
  - `npx supabase login`
  - `npx supabase link --project-ref <ref>`
  - `npx supabase db push`
  - `npx supabase functions deploy <name> --use-api`
- **Backup & Restore**: Logical export & encrypted local backup procedures will be implemented and tested in Phase 7.
