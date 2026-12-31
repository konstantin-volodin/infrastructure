#!/bin/bash
# Backs up app state and photos to S3, encrypted. Cron runs it every night.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports
[ -n "${RESTIC_PASSWORD:-}" ] || ask_backup_keys
cd "$ROOT_DIR"    # cron starts elsewhere

command -v restic >/dev/null || apt-get install -y -q restic
echo "0 4 * * * root bash $ROOT_DIR/scripts/backup.sh 2>&1 | logger -t backup" > /etc/cron.d/backup

restic cat config >/dev/null || restic init || die "can't open the backup; check the four lines"
for key in "${BACKUP_KEYS[@]}"; do env_set "$key" "${!key}"; done

restic backup "$MEDIA_DIR/photos" \
    --exclude "$MEDIA_DIR/photos/thumbs" --exclude "$MEDIA_DIR/photos/encoded-video"

# A database can't be copied while its app writes to it, so each one makes its own
# copy. Immich does this by itself every night, into the photos folder.
umask 077
docker exec norish-postgres pg_dump -U postgres norish > "$CONFIG_DIR/norish.sql"
find "$CONFIG_DIR" -type f \( -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) -print0 |
    while IFS= read -r -d '' db; do
        python3 -c 'import sqlite3, sys; sqlite3.connect(sys.argv[1]).backup(sqlite3.connect(sys.argv[2]))' \
            "$db" "$db.snapshot"
        chown --reference="$db" "$db.snapshot"
    done

# HolyArrs' backups are zips of its database; its artwork is downloaded from the web.
restic backup "$CONFIG_DIR" "$ENV_FILE" \
    --exclude '*.db' --exclude '*.sqlite' --exclude '*.sqlite3' --exclude '*-wal' --exclude '*-shm' \
    --exclude "$CONFIG_DIR/immich-postgres" --exclude "$CONFIG_DIR/norish-postgres" \
    --exclude "$CONFIG_DIR/holyarrs/backups" --exclude "$CONFIG_DIR/holyarrs/artwork" \
    --exclude "$CONFIG_DIR/jellyfin/cache" --exclude "$CONFIG_DIR/jellyfin/log"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune
ok "backup done."
