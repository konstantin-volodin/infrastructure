#!/bin/bash
# Sets up qBittorrent, and the indexers Shelfmark searches through Prowlarr.
# Safe to rerun.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

QBITTORRENT="http://localhost:8080/api/v2"
PROWLARR="http://localhost:9696"
INDEXERS=(Knaben ebookbay thepiratebay limetorrents nyaasi)

gcurl() { app_curl gluetun "$@"; }


configure_qbittorrent() {
    wait_for qbittorrent gcurl "$QBITTORRENT/app/version"

    # Caddy only lets signed-in people through, so no second login behind it.
    # Seed forever: nothing retires a torrent on its own, qbit-manage decides.
    gcurl "$QBITTORRENT/app/setPreferences" --data-urlencode "json={
        \"bypass_auth_subnet_whitelist_enabled\": true,
        \"bypass_auth_subnet_whitelist\": \"${PROXY_SUBNET}\",
        \"current_network_interface\": \"tun0\",
        \"current_interface_name\": \"tun0\",
        \"current_interface_address\": \"\",
        \"upnp\": false,
        \"max_ratio_enabled\": false,
        \"max_seeding_time_enabled\": false,
        \"max_inactive_seeding_time_enabled\": false}"

    # Those miss torrents carrying their own limits; -1 is unlimited.
    gcurl "$QBITTORRENT/torrents/setShareLimits" -d hashes=all \
        -d ratioLimit=-1 -d seedingTimeLimit=-1 -d inactiveSeedingTimeLimit=-1 \
        -d shareLimitAction=Default -d shareLimitsMode=Default

    local books=(-d category=books -d savePath=/data/books)
    gcurl "$QBITTORRENT/torrents/createCategory" "${books[@]}" 2>/dev/null \
        || gcurl "$QBITTORRENT/torrents/editCategory" "${books[@]}"
    ok "qbittorrent configured."
}

add_indexers() {
    wait_for prowlarr gcurl "$PROWLARR/ping"

    local api="$PROWLARR/api/v1/indexer" key="X-Api-Key: $PROWLARR_API_KEY"
    local current schema name body
    current=$(gcurl -H "$key" "$api")
    schema=$(gcurl -H "$key" "$api/schema")

    for name in "${INDEXERS[@]}"; do
        if grep -q "\"definitionName\": *\"$name\"" <<< "$current"; then
            ok "prowlarr: $name already added."
            continue
        fi
        body=$(python3 -c '
import json, sys
indexer = next(i for i in json.load(sys.stdin) if i["definitionName"] == sys.argv[1])
indexer.update(enable=True, appProfileId=1, priority=25)
print(json.dumps(indexer))' "$name" <<< "$schema")
        if gcurl -H "$key" -H "Content-Type: application/json" "$api" -d "$body" >/dev/null 2>&1
        then ok   "prowlarr: $name added."
        else warn "prowlarr: adding $name failed; the site may be down. Re-run 'just up'."
        fi
    done
}


require_root
load_env_exports

info "configuring qbittorrent and prowlarr..."
configure_qbittorrent
add_indexers
