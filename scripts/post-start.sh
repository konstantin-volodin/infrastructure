#!/bin/bash
# Post-start configuration: Pi-hole wildcard DNS, then each app's first run.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports

if command -v tailscale >/dev/null 2>&1; then
    info "waiting for pihole to be ready..."
    until grep -q "blocking is enabled" <<< "$(docker exec pihole pihole status 2>/dev/null)"; do
        sleep 2
    done
    ok "pihole is ready."

    info "configuring pihole wildcard DNS for *.${DOMAIN}..."
    TAILSCALE_IP=$(tailscale ip -4)
    docker exec pihole pihole-FTL --config misc.dnsmasq_lines "[\"address=/.${DOMAIN}/${TAILSCALE_IP}\"]"
    ok "pihole DNS configured."
else
    warn "tailscale not installed — skipping pihole wildcard DNS configuration."
    warn "install tailscale and re-run 'just up' (or set dnsmasq_lines manually) when ready."
fi

bash scripts/media.sh \
    || warn "media mesh configuration incomplete — see log above; re-run 'just media'."

bash scripts/jellyfin.sh \
    || warn "jellyfin setup incomplete — see log above; re-run 'just up'."

bash scripts/kavita.sh \
    || warn "kavita setup incomplete — see log above; re-run 'just up'."

# Norish can't preset an API key, so give its owner the one from .env.
docker exec -i norish-postgres psql -U postgres -qAt norish <<SQL || warn "norish API key not set; re-run 'just up'."
INSERT INTO apikey (id, "userId", name, key)
SELECT 'void-env', id, 'void .env', translate(encode(sha256('$NORISH_API_KEY'), 'base64'), '+/=', '-_')
FROM "user" WHERE "isServerOwner"
ON CONFLICT (id) DO UPDATE SET key = excluded.key
RETURNING '  [✓] norish API key ready.';
SQL

info "left for you, once:"
info "  tailscale admin → DNS → add nameserver ${TAILSCALE_IP:-<tailscale ip>}, restricted to ${DOMAIN}"
info "  each device: open http://ca.${DOMAIN} and trust the certificate"
