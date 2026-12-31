#!/bin/bash
# Hands every app folder and the whole library back to the container user.
# `just up` only does the top level.

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

require_root
load_env_exports

info "this walks every file, so a large library takes a while..."
mapfile -t dirs < <(user_dirs)
chown -R "$PUID:$PGID" "${dirs[@]}"
chmod -R u+rwX "${dirs[@]}"
ok "permissions repaired."
