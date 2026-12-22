#!/bin/bash
# Sanity checks. Both tools are optional; whatever is installed gets used.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

failures=0
mapfile -t SH_FILES < <(find scripts -type f -name '*.sh')


## ===== shell =====

if command -v shellcheck >/dev/null 2>&1; then
    info "running shellcheck..."
    for f in "${SH_FILES[@]}"; do
        shellcheck -x -P SCRIPTDIR --severity=warning "$f" || failures=$((failures+1))
    done
    [ $failures -eq 0 ] && ok "shellcheck passed (${#SH_FILES[@]} files)"
else
    warn "shellcheck not installed — falling back to bash -n"
    for f in "${SH_FILES[@]}"; do
        bash -n "$f" || failures=$((failures+1))
    done
    [ $failures -eq 0 ] && ok "shell syntax OK (${#SH_FILES[@]} files)"
fi


## ===== compose =====

# Keys come from the compose files, not .env.example — catches generated secrets.
seed_validation_env() {
    warn ".env not found — using a temporary one built from .env.example"
    cp "$ENV_EXAMPLE" "$ENV_FILE"
    trap 'rm -f "$ENV_FILE"' EXIT

    local key
    for key in $(grep -rhoE '\$\{[A-Za-z_][A-Za-z0-9_]*' services --include='*.yml' \
                 | cut -c3- | sort -u); do
        env_has_value "$key" || env_set "$key" "validation"
    done

    # These two land in fields that must parse as an address and a GID.
    env_set HOST_IP    "127.0.0.1"
    env_set RENDER_GID "109"
}

if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    info "validating 'docker compose config'..."
    if [ -f "$ENV_FILE" ]; then
        ok "using existing .env"
    else
        seed_validation_env
    fi

    if docker compose -f services/docker-compose.yml --env-file "$ENV_FILE" config -q; then
        ok "docker compose config valid"
    else
        warn "docker compose config failed"
        failures=$((failures+1))
    fi

    info "validating Caddyfile..."
    if docker run --rm -e DOMAIN=voxlab.home \
            -v "$ROOT_DIR/services/caddy/Caddyfile:/etc/caddy/Caddyfile:ro" \
            caddy:latest caddy adapt --config /etc/caddy/Caddyfile >/dev/null
    then ok   "Caddyfile valid"
    else warn "Caddyfile invalid"; failures=$((failures+1))
    fi
else
    warn "docker compose not available — skipping compose and Caddyfile validation"
fi


[ $failures -eq 0 ] || die "validation failed (${failures} issue(s))"
ok "validation passed"
