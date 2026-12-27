#!/bin/bash
# Read-only checks using each application's actual DNS and TLS runtime.
# No passwords, tokens, or application configuration are printed.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env_exports

failures=0
check() {
    local name="$1"
    shift
    if "$@"; then
        ok "$name"
    else
        warn "$name failed"
        failures=$((failures + 1))
    fi
}

check 'Authelia configuration' docker exec authelia authelia validate-config
check 'Redis session store' docker exec authelia-redis redis-cli ping

# Native runtimes exercise the very same CA settings used for token exchange.
node_probe='const https = require("https");
const url = process.argv[1];
const req = https.get(url, {timeout: 10000}, res => {
  let body = "";
  res.on("data", chunk => body += chunk);
  res.on("end", () => {
    try {
      const doc = JSON.parse(body);
      if (res.statusCode !== 200 || doc.issuer !== new URL(url).origin || !doc.token_endpoint) throw Error("Invalid discovery response");
      console.log("OIDC discovery and TLS verified");
    } catch (err) { console.error(err.message); process.exitCode = 1; }
  });
});
req.on("timeout", () => req.destroy(Error("OIDC connection timed out")));
req.on("error", err => { console.error(err.message); process.exitCode = 1; });'

discovery="https://auth.${DOMAIN}/.well-known/openid-configuration"
for container in immich-server actual_budget; do
    check "$container OIDC connectivity" docker exec "$container" node -e "$node_probe" "$discovery"
done

check 'Mealie OIDC connectivity' docker exec mealie python -c '
import json, os, ssl, urllib.request
url = os.environ["OIDC_CONFIGURATION_URL"]
context = ssl.create_default_context(cafile=os.environ["OIDC_TLS_CACERTFILE"])
with urllib.request.urlopen(url, context=context, timeout=10) as response:
    doc = json.load(response)
    assert doc["issuer"] == url.split("/.well-known/")[0]
    assert doc["token_endpoint"]
print("OIDC discovery and TLS verified")
'

[ "$failures" -eq 0 ] || die "$failures SSO checks failed"
ok 'SSO connectivity checks passed; interactive login and account linking still require verification.'
