#!/bin/bash
# Backs up app state and photos to S3, encrypted. Cron runs it every Sunday.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports
cd "$ROOT_DIR"    # cron starts elsewhere

compose=(docker compose -f services/docker-compose.yml --env-file "$ENV_FILE")

# Don't stop anything for a backup that can't run.
restic cat config >/dev/null || die "can't open the backup repository; see docs/setup.md"

# Databases only copy safely while their apps are stopped.
trap '"${compose[@]}" start' EXIT
"${compose[@]}" stop
restic backup "$CONFIG_DIR" "$ENV_FILE"
"${compose[@]}" start
trap - EXIT

restic backup "$MEDIA_DIR/photos" \
    --exclude "$MEDIA_DIR/photos/thumbs" --exclude "$MEDIA_DIR/photos/encoded-video"
restic forget --keep-last 5 --prune
ok "backup done."
