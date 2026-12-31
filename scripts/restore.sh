#!/bin/bash
# Brings everything back from the S3 backup. Run through `just restore`.

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT_DIR"

compose=(docker compose -f services/docker-compose.yml --env-file "$ENV_FILE")

require_root
[ -f "$ENV_FILE" ] || ENV_FILE=.env.example load_env_exports    # a new host: default folders
[ ! -f "$ENV_FILE" ] || load_env_exports

if [ -z "${RESTIC_PASSWORD:-}" ]; then
    info "paste the four backup lines from KeePass, then press enter (they stay hidden):"
    for _ in {1..4}; do
        IFS='=' read -rs key value
        [[ "$key" =~ ^(RESTIC|AWS)_[A-Z_]+$ ]] || die "that isn't one of the four lines"
        export "$key=${value//\'/}"
    done
fi

command -v restic >/dev/null || apt-get install -y -q restic
restic cat config >/dev/null || die "can't open the backup; check the four lines"

if [ -d "$CONFIG_DIR" ]; then
    read -rp "  this host already has data; type yes to go back to the last backup: " answer
    [ "$answer" = yes ] || die "nothing changed"
    [ ! -f "$ENV_FILE" ] || "${compose[@]}" down
    mv "$CONFIG_DIR" "$CONFIG_DIR.old-$(date +%s)"
fi

restic restore latest --path "$CONFIG_DIR" --target /
[ -f "$ENV_FILE" ] || die "the backup's .env belongs to another folder; clone the repo where it was before"
restic restore latest --path "$MEDIA_DIR/photos" --target /

find "$CONFIG_DIR" -name '*.snapshot' -print0 |
    while IFS= read -r -d '' copy; do mv "$copy" "${copy%.snapshot}"; done

"${compose[@]}" up -d norish-postgres
norish_db=(docker exec -i norish-postgres psql -h 127.0.0.1 -U postgres -q -v ON_ERROR_STOP=1 norish)
wait_for "norish's database" "${norish_db[@]}" -c ''
"${norish_db[@]}" < "$CONFIG_DIR/norish.sql" >/dev/null
ok "restored."
