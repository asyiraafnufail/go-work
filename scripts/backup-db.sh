#!/usr/bin/env bash
set -euo pipefail

# Encrypted PostgreSQL logical backup for Supabase Free Tier
# Usage: DATABASE_URL="postgresql://..." BACKUP_PASSPHRASE="..." ./scripts/backup-db.sh

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE is required}"

OUT_DIR="${1:-./backups}"
mkdir -p "$OUT_DIR"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT_FILE="${OUT_DIR}/go-work-${STAMP}.sql.enc"

pg_dump "$DATABASE_URL" --no-owner --no-acl \
  | openssl enc -aes-256-cbc -salt -pbkdf2 -pass env:BACKUP_PASSPHRASE -out "$OUT_FILE"

echo "Encrypted backup created: $OUT_FILE"
