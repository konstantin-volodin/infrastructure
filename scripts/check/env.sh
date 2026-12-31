#!/bin/bash
# Checks that .env values with special characters read back unchanged.

set -Eeuo pipefail

ENV_FILE=$(mktemp)
trap 'rm -f "$ENV_FILE"' EXIT
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

for value in 'plain' 'a&b' 'a|b' 'a\b' 'a$HOME' 'a b' 'a#b' 'a"b' ''; do
    env_set KEY "$value"    # first adds the line, then replaces it
    env_set KEY "$value"
    KEY="unset"
    load_env_exports
    [ "$KEY" = "$value" ] || die ".env turned '$value' into '$KEY'"
done
if env_has_value KEY; then die "an empty .env value counts as set"; fi
ok ".env values survive"
