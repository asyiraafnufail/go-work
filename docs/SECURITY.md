# Security & Privacy

- **RBAC & RLS**: Enforced on PostgreSQL via Row Level Security; never rely on frontend-only checks.
- **Secrets**: Never place `SUPABASE_SERVICE_ROLE_KEY` in `apps/mobile` or `apps/admin`.
- **Privacy**: Foreground GPS only during check-in/out; no IMEI collection; selfie verification stored in private Supabase Storage bucket with 90-day retention.
- **Risk Handling**: Outside radius / poor GPS accuracy (>50m) -> reject; inside radius with anomaly -> `needs_review` + `security_events`.
