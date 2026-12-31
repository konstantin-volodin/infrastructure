#!/bin/bash
# Backs up app state and photos to S3, encrypted. Cron runs it every night.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports
[ -n "${RESTIC_PASSWORD:-}" ] || die "run scripts/backup-setup.sh on your computer first"
cd "$ROOT_DIR"    # cron starts elsewhere

compose=(docker compose -f services/docker-compose.yml --env-file "$ENV_FILE")

command -v restic >/dev/null || apt-get install -y -q restic
echo "0 4 * * * root bash $ROOT_DIR/scripts/backup.sh 2>&1 | logger -t backup" > /etc/cron.d/backup

# Don't stop anything for a backup that can't run.
restic cat config >/dev/null || restic init || die "can't open the backup repository"

# Databases only copy safely while their apps are stopped.
trap '"${compose[@]}" start' EXIT
"${compose[@]}" stop
# HolyArrs' backups are zips of its live database; its artwork is downloaded from the web.
restic backup "$CONFIG_DIR" "$ENV_FILE" \
    --exclude "$CONFIG_DIR/holyarrs/backups" --exclude "$CONFIG_DIR/holyarrs/artwork"
"${compose[@]}" start
trap - EXIT

restic backup "$MEDIA_DIR/photos" \
    --exclude "$MEDIA_DIR/photos/thumbs" --exclude "$MEDIA_DIR/photos/encoded-video"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune
ok "backup done."
