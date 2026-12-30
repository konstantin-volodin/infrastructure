#!/bin/bash
# Checks the scripts, compose files and Caddyfile. Needs only docker.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

docker run --rm -v "$ROOT_DIR:/mnt:ro" koalaman/shellcheck:stable \
    -x -P SCRIPTDIR --severity=warning scripts/*.sh
ok "scripts valid"

docker compose -f services/docker-compose.yml config -q --no-interpolate
ok "compose files valid"

docker run --rm -e DOMAIN=voxlab.home -v "$ROOT_DIR/services/caddy/Caddyfile:/Caddyfile:ro" \
    caddy:latest caddy adapt --config /Caddyfile >/dev/null
ok "Caddyfile valid"

docker run --rm -v "$ROOT_DIR/services/backrest/backrest.json:/config.json:ro" \
    ghcr.io/garethgeorge/backrest:v1.15.1 /backrest --validate-config --external-config /config.json >/dev/null
ok "backrest config valid"
