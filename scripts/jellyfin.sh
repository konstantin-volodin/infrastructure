#!/bin/bash
# Completes Jellyfin's first-run wizard: admin account, libraries, QuickSync.
# Safe to rerun, and skips an install whose admin password is not in .env.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

CLIENT='MediaBrowser Client="setup", Device="void", DeviceId="setup", Version="1"'
TOKEN=""


api() {
    local method=$1 path=$2 body=${3:-}
    docker run --rm --network container:jellyfin "$CURL_IMAGE" -fsS --max-time 30 \
        -X "$method" "http://localhost:8096${path}" \
        -H "Authorization: ${CLIENT}${TOKEN:+, Token=\"$TOKEN\"}" \
        -H "Content-Type: application/json" ${body:+-d "$body"}
}

wait_ready() {
    for _ in {1..60}; do
        [ "$(api GET /health 2>/dev/null)" = Healthy ] && return
        sleep 2
    done
    die "jellyfin unreachable after 120s"
}

create_admin() {
    api GET  /Startup/User > /dev/null
    api POST /Startup/User "{\"Name\":\"vox\",\"Password\":\"${JELLYFIN_PASSWORD}\"}"
    api POST /Startup/Complete
    ok "jellyfin admin 'vox' created."
}

sign_in() {
    TOKEN=$(api POST /Users/AuthenticateByName \
        "{\"Username\":\"vox\",\"Pw\":\"${JELLYFIN_PASSWORD}\"}" 2>/dev/null | json AccessToken 2>/dev/null)
}

add_library() {
    if grep -q "\"Name\":\"$1\"" <<< "$(api GET /Library/VirtualFolders)"; then
        ok "jellyfin library $1 already added."
        return
    fi
    api POST "/Library/VirtualFolders?name=$1&collectionType=$2&paths=$3&refreshLibrary=true" \
        '{"LibraryOptions":{"EnableRealtimeMonitor":true}}'
    ok "jellyfin library $1 → $3"
}

enable_quicksync() {
    local settings
    settings=$(api GET /System/Configuration/encoding | python3 -c '
import json, sys
settings = json.load(sys.stdin)
if settings["HardwareAccelerationType"] == "none":
    settings["HardwareAccelerationType"] = "qsv"
print(json.dumps(settings))')
    api POST /System/Configuration/encoding "$settings"
    ok "jellyfin hardware transcoding on."
}


main() {
    require_root
    load_env_exports

    info "configuring jellyfin..."
    wait_ready
    if [ "$(api GET /System/Info/Public | json StartupWizardCompleted)" = False ]; then
        create_admin
    fi
    if ! sign_in; then
        ok "jellyfin has its own admin, leaving it alone."
        return
    fi

    add_library Shows  tvshows /data/tv
    add_library Movies movies  /data/movies
    enable_quicksync
}

main "$@"
