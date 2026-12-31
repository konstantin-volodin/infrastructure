#!/bin/bash
# Shared helpers. Sourcing this only defines things.

## ===== logging =====

info() { echo "  [·] $*"; }
ok()   { echo "  [✓] $*"; }
warn() { echo "  [!] $*"; }
die()  { echo "  [✗] $*" >&2; exit 1; }


## ===== location =====

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$ROOT_DIR/.env}"


## ===== .env accessors =====

env_has_value() { grep -q "^$1='\?[^']" "$ENV_FILE"; }

# Single quotes keep bash and compose from expanding the value.
env_set() {
    local key="$1" value="'$2'"
    [[ "$2" != *\'* ]] || die "$key can't contain a single quote"
    if grep -q "^${key}=" "$ENV_FILE"; then
        value=$(sed 's/[&|\]/\\&/g' <<< "$value")
        sed -i "s|^${key}=.*|${key}=${value}|" "$ENV_FILE"
    else
        printf '%s=%s\n' "$key" "$value" >> "$ENV_FILE"
    fi
}


## ===== apis =====

# curl from inside a container's network: app_curl <container> <curl args>
app_curl() { docker run --rm --network "container:$1" curlimages/curl:8.11.1 -fsS --max-time 30 "${@:2}"; }

# wait_for <name> <command that succeeds once it is up>
wait_for() {
    for _ in {1..60}; do
        "${@:2}" >/dev/null 2>&1 && return
        sleep 2
    done
    die "$1 unreachable after 120s"
}

# print one key of the JSON object on stdin
json() { python3 -c 'import json,sys; print(json.load(sys.stdin)[sys.argv[1]])' "$1"; }


## ===== runtime =====

require_root() {
    [[ $EUID -eq 0 ]] || die "needs root; run it through 'just', which asks for sudo"
}

load_env_exports() {
    [ -f "$ENV_FILE" ] || die "missing .env; run 'just up' first"
    set -a
    # shellcheck source=../.env
    source "$ENV_FILE"
    set +a
}


## ===== storage =====

# Dirs the PUID/PGID containers write into. Anything absent is deliberate:
# postgres owns its data as 999; authelia, caddy and pi-hole run as root.
user_dirs() {
    printf '%s\n' \
        "$CONFIG_DIR"/{qbittorrent,qbit-manage,holyarrs,prowlarr} \
        "$CONFIG_DIR"/{jellyfin,shelfmark,kavita,budget,vaultwarden} \
        "$MEDIA_DIR"/{downloads,tv,movies,books,comics,photos} \
        "$MEDIA_DIR"/downloads/holyarrs \
        "$CACHE_DIR"/jellyfin
}
