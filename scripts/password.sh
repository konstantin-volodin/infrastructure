#!/bin/bash
# Sets the Authelia password. Only its hash is saved.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports

MIN_LENGTH=12    # same as password_policy in services/authelia/configuration.yml
USERS_DB="${CONFIG_DIR}/authelia/users_database.yml"

while true; do
    read -rsp "  [?] new authelia password for vox (${MIN_LENGTH}+ characters): " password; echo
    read -rsp "  [?] same again: " again; echo
    if   [ "$password" != "$again" ];          then warn "they don't match, try again."
    elif [ ${#password} -lt "$MIN_LENGTH" ];   then warn "too short, try again."
    else break
    fi
done

hash=$(docker run --rm authelia/authelia:latest \
        authelia crypto hash generate argon2 --password "$password" | sed -n 's/^Digest: //p')
[ -n "$hash" ] || die "could not hash the password; nothing changed."

sed -i "s|^    password:.*|    password: '${hash}'|" "$USERS_DB"
grep -qF "$hash" "$USERS_DB" || die "no password line in ${USERS_DB}; nothing changed."
chmod 600 "$USERS_DB"
ok "authelia password set."
