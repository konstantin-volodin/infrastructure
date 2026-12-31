#!/bin/bash

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT_DIR"

compose=(docker compose -f services/docker-compose.yml --env-file "$ENV_FILE")

require_root
ENV_FILE=.env.example load_env_exports    # a new .env only has the backup lines
[ ! -f "$ENV_FILE" ] || load_env_exports
[ -n "${RESTIC_PASSWORD:-}" ] || die "add the four backup lines from KeePass to .env first"

command -v restic >/dev/null || apt-get install -y -q restic
restic cat config >/dev/null || die "can't open the backup; check the four lines"

if [ -d "$CONFIG_DIR" ]; then
    read -rp "  this host already has data; type yes to go back to the last backup: " answer
    [ "$answer" = yes ] || die "nothing changed"
    "${compose[@]}" down
    mv "$CONFIG_DIR" "$CONFIG_DIR.old-$(date +%s)"
fi

restic restore latest --path "$CONFIG_DIR" --target /
env_has_value DB_PASSWORD || die "clone the repo to the same folder as before"
restic restore latest --path "$MEDIA_DIR/photos" --target /

find "$CONFIG_DIR" -name '*.snapshot' -print0 |
    while IFS= read -r -d '' copy; do mv "$copy" "${copy%.snapshot}"; done

"${compose[@]}" up -d norish-postgres
norish_db=(docker exec -i norish-postgres psql -h 127.0.0.1 -U postgres -q -v ON_ERROR_STOP=1 norish)
wait_for "norish's database" "${norish_db[@]}" -c ''
"${norish_db[@]}" < "$CONFIG_DIR/norish.sql" >/dev/null
ok "restored."
