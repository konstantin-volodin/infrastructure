#!/bin/bash
# Checks the scripts, compose files and Caddyfile. Needs only docker.

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
cd "$ROOT_DIR"

docker run --rm -v "$ROOT_DIR:/mnt:ro" koalaman/shellcheck:stable \
    -x -P SCRIPTDIR --severity=warning scripts/*.sh scripts/*/*.sh
ok "scripts valid"

bash scripts/check/env.sh

docker compose -f services/docker-compose.yml config -q --no-interpolate
ok "compose files valid"

docker run --rm -e DOMAIN=voxlab.home -v "$ROOT_DIR/services/caddy/Caddyfile:/Caddyfile:ro" \
    caddy:latest caddy adapt --config /Caddyfile >/dev/null
ok "Caddyfile valid"
