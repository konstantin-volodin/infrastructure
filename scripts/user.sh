#!/bin/bash
# Prints a one-time link where someone chooses their own Authelia password.
# usage: user.sh <name> [email]    an email adds them first

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports

NAME="$1"
EMAIL="${2:-}"
USERS_DB="${CONFIG_DIR}/authelia/users_database.yml"
INBOX="${CONFIG_DIR}/authelia/notification.txt"    # authelia's emails land here

known() { grep -q "^ *${NAME}:" "$USERS_DB"; }

if [ -n "$EMAIL" ]; then
    known && die "${NAME} already exists. for a new link: just user ${NAME}"
    # A throwaway password nobody sees, until they choose their own.
    random=$(openssl rand -hex 24)
    printf '%s\n' "$random" "$random" | bash scripts/password.sh "$NAME" "$EMAIL" > /dev/null
    docker restart authelia > /dev/null
    ok "${NAME} added."
fi
known || die "no user ${NAME}. add them with: just user ${NAME} <email>"

: > "$INBOX"
docker run --rm --network proxy "$CURL_IMAGE" -fsSk --retry 10 --retry-all-errors --retry-delay 2 \
    -H "Content-Type: application/json" -d "{\"username\":\"${NAME}\"}" \
    "https://auth.${DOMAIN}/api/reset-password/identity/start" > /dev/null
link=$(grep -om1 'https://[^ ]*/reset-password/step2?token=[^ ]*' "$INBOX") || die "authelia made no link."

info "send this to ${NAME}. it works once, for 24 hours:"
echo "$link"
