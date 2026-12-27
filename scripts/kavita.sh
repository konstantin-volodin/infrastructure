#!/bin/bash
# Completes Kavita's first run: admin account, libraries, Authelia login.
# Safe to rerun, and skips an install whose admin password is not in .env.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

TOKEN=""


api() {
    local method=$1 path=$2 body=${3:-}
    docker run --rm --network container:kavita "$CURL_IMAGE" -fsS --max-time 30 \
        -X "$method" "http://localhost:5000/api${path}" \
        ${TOKEN:+-H "Authorization: Bearer $TOKEN"} \
        -H "Content-Type: application/json" ${body:+-d "$body"}
}

wait_ready() {
    for _ in {1..60}; do
        api GET /health >/dev/null 2>&1 && return
        sleep 2
    done
    die "kavita unreachable after 120s"
}

# Kavita links the Authelia login to this account by email.
create_admin() {
    local email
    email=$(python3 -c 'import sys, yaml; print(yaml.safe_load(sys.stdin)["users"]["vox"]["email"])' \
        < "${CONFIG_DIR}/authelia/users_database.yml")
    [ -n "$email" ] || die "no email found in authelia's users database"
    TOKEN=$(api POST /Account/register \
        "{\"username\":\"vox\",\"email\":\"${email}\",\"password\":\"${KAVITA_PASSWORD}\"}" | json token)
    ok "kavita admin 'vox' created."
}

sign_in() {
    TOKEN=$(api POST /Account/login \
        "{\"username\":\"vox\",\"password\":\"${KAVITA_PASSWORD}\"}" 2>/dev/null | json token 2>/dev/null)
}

# type: 1 = comic, 2 = book. metadata: 2 = Hardcover, 4 = ComicBookRoundup.
add_library() {
    if grep -q "\"name\":\"$1\"" <<< "$(api GET /Library/libraries)"; then
        ok "kavita library $1 already added."
        return
    fi
    api POST /Library/create "{\"id\":0,\"name\":\"$1\",\"type\":$2,\"folders\":[\"$3\"],\"metadataProvider\":$4,
        \"fileGroupTypes\":[1,2,3,4],\"excludePatterns\":[],\"folderWatchMode\":1,
        \"includeInDashboard\":true,\"includeInSearch\":true,\"enableMetadata\":true}" > /dev/null
    ok "kavita library $1 → $3"
}

enable_sso() {
    local settings
    settings=$(api GET /Settings)
    if grep -q '"enabled":true' <<< "$settings"; then
        ok "kavita already signs in through authelia."
        return
    fi
    settings=$(python3 -c '
import json, os, sys
settings = json.load(sys.stdin)
settings["oidcConfig"].update(
    enabled=True, autoLogin=True, providerName="Authelia", clientId="kavita",
    authority="https://auth." + os.environ["DOMAIN"],
    secret=os.environ["KAVITA_OIDC_SECRET"])
print(json.dumps(settings))' <<< "$settings")
    api POST /Settings "$settings" > /dev/null
    docker restart kavita > /dev/null
    ok "kavita signs in through authelia."
}


main() {
    require_root
    load_env_exports

    info "configuring kavita..."
    wait_ready
    if [ "$(api GET /Admin/exists)" = false ]; then
        create_admin
    elif ! sign_in; then
        ok "kavita has its own admin, leaving it alone."
        return
    fi

    add_library Books  2 /books  2
    add_library Comics 1 /comics 4
    enable_sso
}

main "$@"
