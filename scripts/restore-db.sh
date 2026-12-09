#!/usr/bin/env bash
set -euo pipefail

# Restore encrypted PostgreSQL logical backup
# Usage: DATABASE_URL="postgresql://..." BACKUP_PASSPHRASE="..." ./scripts/restore-db.sh ./backups/go-work-....sql.enc

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${BACKUP_PASSPHRASE:?BACKUP_PASSPHRASE is required}"
BACKUP_FILE="${1:?Path to .sql.enc backup file is required}"

openssl enc -d -aes-256-cbc -pbkdf2 -pass env:BACKUP_PASSPHRASE -in "$BACKUP_FILE" \
  | psql "$DATABASE_URL" -v ON_ERROR_STOP=1

echo "Restore completed from: $BACKUP_FILE"
