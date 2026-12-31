#!/bin/bash
# Post-start configuration: Pi-hole wildcard DNS, then each app's first run.

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
cd "$ROOT_DIR"

require_root
load_env_exports

wait_for pihole sh -c 'docker exec pihole pihole status | grep -q "blocking is enabled"'
TAILSCALE_IP=$(tailscale ip -4)
docker exec pihole pihole-FTL --config misc.dnsmasq_lines "[\"address=/.${DOMAIN}/${TAILSCALE_IP}\"]"
ok "pihole points *.${DOMAIN} at ${TAILSCALE_IP}."

for app in media jellyfin kavita; do
    bash "scripts/apps/$app.sh" || warn "$app setup incomplete, see above; re-run 'just up'."
done

# Norish can't preset an API key, so give its owner the one from .env.
docker exec -i norish-postgres psql -U postgres -qAt -v ON_ERROR_STOP=1 norish <<SQL || warn "norish API key not set; re-run 'just up'."
INSERT INTO apikey (id, "userId", name, key)
SELECT 'void-env', id, 'void .env', translate(encode(sha256('$NORISH_API_KEY'), 'base64'), '+/=', '-_')
FROM "user" WHERE "isServerOwner"
ON CONFLICT (id) DO UPDATE SET key = excluded.key
RETURNING '  [✓] norish API key ready.';
SQL

info "left for you, once:"
info "  tailscale admin → DNS → add nameserver ${TAILSCALE_IP}, restricted to ${DOMAIN}"
info "  each device: open http://ca.${DOMAIN} and trust the certificate"
