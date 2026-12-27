#!/bin/bash
# Sets an Authelia password. Only its hash is saved.
# usage: password.sh [name] [email]    an email adds the user if they are new

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_root
load_env_exports

MIN_LENGTH=12    # same as password_policy in services/authelia/configuration.yml
USERS_DB="${CONFIG_DIR}/authelia/users_database.yml"
NAME="${1:-vox}"
EMAIL="${2:-}"

[[ "$NAME" =~ ^[a-z][a-z0-9_-]*$ ]] || die "use lowercase letters and numbers for the name."
[ -n "$EMAIL" ] || grep -q "^ *${NAME}:" "$USERS_DB" || die "no user ${NAME}. add them with: just user ${NAME} <email>"

while true; do
    read -rsp "  [?] new authelia password for ${NAME} (${MIN_LENGTH}+ characters): " password; echo
    read -rsp "  [?] same again: " again; echo
    if   [ "$password" != "$again" ];          then warn "they don't match, try again."
    elif [ ${#password} -lt "$MIN_LENGTH" ];   then warn "too short, try again."
    else break
    fi
done

hash=$(docker run --rm authelia/authelia:latest \
        authelia crypto hash generate argon2 --password "$password" | sed -n 's/^Digest: //p')
[ -n "$hash" ] || die "could not hash the password; nothing changed."

python3 - "$USERS_DB" "$NAME" "$EMAIL" "$hash" << 'EOF'
import sys, yaml
path, name, email, password = sys.argv[1:]
with open(path) as f:
    db = yaml.safe_load(f)
user = db["users"].setdefault(name, {"disabled": False, "displayname": name, "email": email, "groups": []})
user["password"] = password
text = yaml.safe_dump(db, sort_keys=False)
with open(path, "w") as f:
    f.write(text)
EOF
ok "authelia password set for ${NAME}."
