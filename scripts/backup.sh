#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports
[ -n "${RESTIC_PASSWORD:-}" ] || die "add the four backup lines from KeePass to .env first"
cd "$ROOT_DIR"    # cron starts elsewhere

command -v restic >/dev/null || apt-get install -y -q restic
echo "0 4 * * * root bash $ROOT_DIR/scripts/backup.sh 2>&1 | logger -t backup" > /etc/cron.d/backup

restic cat config >/dev/null || restic init || die "can't open the backup repository"

restic backup "$MEDIA_DIR/photos" \
    --exclude "$MEDIA_DIR/photos/thumbs" --exclude "$MEDIA_DIR/photos/encoded-video"

# Copying a live database corrupts it, so export each one. Immich exports its own.
umask 077
docker exec norish-postgres pg_dump -U postgres norish > "$CONFIG_DIR/norish.sql"
find "$CONFIG_DIR" -type f \( -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) -print0 |
    while IFS= read -r -d '' db; do
        python3 -c 'import sqlite3, sys; sqlite3.connect(sys.argv[1]).backup(sqlite3.connect(sys.argv[2]))' \
            "$db" "$db.snapshot"
        chown --reference="$db" "$db.snapshot"
    done

restic backup "$CONFIG_DIR" "$ENV_FILE" \
    --exclude '*.db' --exclude '*.sqlite' --exclude '*.sqlite3' --exclude '*-wal' --exclude '*-shm' \
    --exclude "$CONFIG_DIR/immich-postgres" --exclude "$CONFIG_DIR/norish-postgres" \
    --exclude "$CONFIG_DIR/holyarrs/backups" --exclude "$CONFIG_DIR/holyarrs/artwork" \
    --exclude "$CONFIG_DIR/jellyfin/cache" --exclude "$CONFIG_DIR/jellyfin/log"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune
ok "backup done."
