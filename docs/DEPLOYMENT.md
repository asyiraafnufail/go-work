# Deployment & Operations

- **Infrastructure Target**: Rp0/month (Supabase Free Tier + free static hosting for Admin Web).

## Android Emulator Testing (Dev)
1. Start your Android Emulator and set mock GPS coordinates in **Extended Controls (`...`) → Location** to `-6.200000, 106.816666` (matching `Demo Company`).
2. Run the app:
   ```bash
   cd apps/mobile
   flutter run --dart-define-from-file=.env
   ```
3. Build a debug APK for emulator/device testing:
   ```bash
   cd apps/mobile
   flutter build apk --debug --dart-define-from-file=.env
   ```

## Admin Web Deployment
- Build static bundle: `cd apps/admin && npm run build` (`dist/`).
- Deploy `apps/admin/dist/` to any free static host (Cloudflare Pages, Vercel, Netlify) with `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.

## Production Supabase Setup
1. Create a separate Production project on Supabase Free Tier.
2. Push migrations (`0001` through `0009`) via `npx supabase db push` and deploy `admin-create-employee` via `npx supabase functions deploy admin-create-employee --use-api`.
3. Enable **Leaked Password Protection** in Supabase Auth settings.
4. Update `companies` with real company name, office coordinates, radius, and shift templates.

## Encrypted Backup & Restore
- Backup: `DATABASE_URL="..." BACKUP_PASSPHRASE="..." ./scripts/backup-db.sh`
- Restore: `DATABASE_URL="..." BACKUP_PASSPHRASE="..." ./scripts/restore-db.sh ./backups/go-work-<timestamp>.sql.enc`

## iOS Sideload & Android Release via GitHub Actions
1. Add `SUPABASE_URL` and `SUPABASE_ANON_KEY` under **GitHub Repo → Settings → Secrets and variables → Actions**.
2. Open **Actions → Build Mobile (iOS Sideload IPA & Android APK) → Run workflow**.
3. Download `go-work-ios-sideload-ipa` from Artifacts and sideload onto your iPhone using **Sideloadly** or **AltStore** (signed with your free Apple ID).
