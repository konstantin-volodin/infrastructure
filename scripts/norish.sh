#!/bin/bash
# Registers NORISH_API_KEY from .env as an API key of the Norish owner.
# Safe to rerun: a new key in .env replaces the old one.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"


wait_ready() {
    for _ in {1..60}; do
        docker run --rm --network container:norish "$CURL_IMAGE" -fsS --max-time 5 \
            http://localhost:3000/api/v1/health/live >/dev/null 2>&1 && return
        sleep 2
    done
    die "norish unreachable after 120s"
}

# Norish has no way to preset a key, so this writes the row it would: the
# unpadded base64url SHA-256 of the key.
register_key() {
    local hash
    hash=$(printf %s "$NORISH_API_KEY" | openssl dgst -sha256 -binary | base64 | tr '+/' '-_' | tr -d '=')
    docker exec -i norish-postgres psql -U postgres -d norish -qAt -v ON_ERROR_STOP=1 -v hash="$hash" <<'SQL'
INSERT INTO apikey (id, "userId", name, key)
SELECT 'void-env', id, 'void .env', :'hash' FROM "user" WHERE "isServerOwner"
ON CONFLICT (id) DO UPDATE SET key = excluded.key
RETURNING id;
SQL
}


main() {
    require_root
    load_env_exports

    info "configuring norish..."
    wait_ready
    if [ -n "$(register_key)" ]; then
        ok "norish API key ready: NORISH_API_KEY in .env."
    else
        warn "norish has no owner yet — sign in at https://recipes.${DOMAIN}, then re-run 'just up'."
    fi
}

main "$@"
