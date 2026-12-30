#!/bin/bash
# Fills in .env and prepares what the containers need before they start.
# Safe to rerun: existing secrets, keys and settings are kept.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SECRETS=(
    DB_PASSWORD
    AUTHELIA_JWT_PASSWORD
    AUTHELIA_SESSION_SECRET
    AUTHELIA_STORAGE_ENCRYPTION_KEY
    AUTHELIA_OIDC_HMAC_SECRET
    IMMICH_OIDC_SECRET
    NORISH_OIDC_SECRET
    NORISH_DB_PASSWORD
    NORISH_OBSCURA_TOKEN
    NORISH_API_KEY
    JELLYFIN_OIDC_SECRET
    JELLYFIN_PASSWORD
    KAVITA_OIDC_SECRET
    KAVITA_PASSWORD
    HOLYARRS_PASSWORD
)

JELLYFIN_SSO_VERSION="1.0.0.5"
JELLYFIN_SSO_URL="https://github.com/voc0der/jellyfin-plugin-sso/releases/download/${JELLYFIN_SSO_VERSION}/SSO_Authentication_${JELLYFIN_SSO_VERSION}.zip"
JELLYFIN_SSO_SHA256="bb1871ea289b34c8ef242d76949f93a77f0ec0b1268086397bc275c4f9deb1ce"


fill_env() {
    [ -f "$ENV_FILE" ] || cp .env.example "$ENV_FILE"
    chown "$(id -u "$SUDO_USER"):$(id -g "$SUDO_USER")" "$ENV_FILE"
    chmod 600 "$ENV_FILE"

    # variables added to .env.example since this .env was made
    local line
    while read -r line; do
        grep -q "^${line%%=*}=" "$ENV_FILE" || echo "$line" >> "$ENV_FILE"
    done < <(grep '^[A-Z]' .env.example)

    env_set HOST_IP "$(hostname -I | awk '{print $1}')"
    env_set PUID "$(id -u "$SUDO_USER")"
    env_set PGID "$(id -g "$SUDO_USER")"
    env_set RENDER_GID "$(getent group render | cut -d: -f3)"

    local key value
    for key in "${SECRETS[@]}"; do
        env_has_value "$key" || env_set "$key" "$(openssl rand -hex 64)"
    done
    if ! env_has_value PROTONVPN_OPENVPN_USER; then
        read -rp "  ProtonVPN OpenVPN username (from account.protonvpn.com/account#openvpn): " value
        env_set PROTONVPN_OPENVPN_USER "$value"
    fi
    if ! env_has_value PROTONVPN_OPENVPN_PASSWORD; then
        read -rsp "  ProtonVPN OpenVPN password: " value; echo
        env_set PROTONVPN_OPENVPN_PASSWORD "$value"
    fi
    ok ".env ready."
}

# Docker creates the folders not listed here, owned by root.
create_folders() {
    local dirs
    mapfile -t dirs < <(user_dirs)
    mkdir -p "$CONFIG_DIR"/{authelia/{secrets,log},ca,caddy/{data,config}} "${dirs[@]}"

    # Top level only; `just permissions` walks the whole library.
    chown "$PUID:$PGID" "${dirs[@]}"
    chown -R "$PUID:$PGID" "$CONFIG_DIR"/{authelia,caddy,homepage,immich,norish} "$CACHE_DIR"/immich-model-cache
    # One-time migration for existing hosts where immich-server ran as root.
    if [ -n "$(find "$MEDIA_DIR/photos" -maxdepth 2 -user 0 -print -quit 2>/dev/null)" ]; then
        chown -R "$PUID:$PGID" "$MEDIA_DIR/photos"
    fi
    chmod 700 \
        "$CONFIG_DIR"/{authelia,authelia/secrets,caddy,homepage,immich,norish} \
        "$CONFIG_DIR"/{qbittorrent,qbit-manage,holyarrs,prowlarr} \
        "$CONFIG_DIR"/{jellyfin,shelfmark,kavita}

    # Pre-create DB/cache dirs with container UIDs so they can start non-root.
    install -d -m 700 -o 999 -g 1000 "$CONFIG_DIR/authelia-redis"
    install -d -m 700 -o 999 -g 999  "$CONFIG_DIR/immich-postgres" "$CONFIG_DIR/norish-valkey"
    install -d -m 700 -o 70  -g 70   "$CONFIG_DIR/norish-postgres"
    ok "folders ready."
}

create_certificate() {
    cd "$CONFIG_DIR/ca"
    if [ ! -f combined-ca.crt ]; then
        openssl req -x509 -newkey rsa:4096 -sha256 -days 3650 -nodes \
            -keyout internal-ca.key -out internal-ca.crt -subj "/CN=Void Internal CA"
        cat /etc/ssl/certs/ca-certificates.crt internal-ca.crt > combined-ca.crt
    fi
    chown "$PUID:$PGID" internal-ca.key
    chmod 600 internal-ca.key
    cd "$ROOT_DIR"
    ok "certificate ready."
}

setup_authelia() {
    local users="$CONFIG_DIR/authelia/users_database.yml"
    local key="$CONFIG_DIR/authelia/secrets/oidc.jwks.key"

    [ -f "$users" ] || cp services/authelia/users_database.yml.tmpl "$users"
    grep -Eq '^    password: *[^ ]' "$users" || bash scripts/password.sh
    [ -f "$key" ] || openssl genrsa -out "$key" 2048
    chown "$PUID:$PGID" "$users" "$key"
    chmod 600 "$users" "$key"
    ok "authelia ready."
}

# Copied rather than mounted: these apps write to their own settings files.
copy_settings() {
    rm -f "$CONFIG_DIR/immich/immich.json"
    envsubst < services/immich/immich.json.tmpl \
        | install -m 600 -o "$PUID" -g "$PGID" /dev/stdin "$CONFIG_DIR/immich/immich.json"
    install -m 644 -o "$PUID" -g "$PGID" services/homepage/config/* "$CONFIG_DIR/homepage"
    install -m 644 -o "$PUID" -g "$PGID" \
        services/media-automation/qbit-manage.yml "$CONFIG_DIR/qbit-manage/config.yml"

    # ubuntu 26.04's install can't overwrite a file from stdin
    rm -f "$CONFIG_DIR/holyarrs/owner-password"
    install -m 600 -o "$PUID" -g "$PGID" /dev/stdin "$CONFIG_DIR/holyarrs/owner-password" \
        <<< "$HOLYARRS_PASSWORD"
    ok "settings copied."
}

# The apps in its network reach qBittorrent without a password.
setup_qbittorrent() {
    local dir="$CONFIG_DIR/qbittorrent/qBittorrent"
    [ -f "$dir/qBittorrent.conf" ] && return
    mkdir -p "$dir"
    printf '[Preferences]\nWebUI\\LocalHostAuth=false\n' > "$dir/qBittorrent.conf"
    chown -R "$PUID:$PGID" "$dir"
    ok "qbittorrent ready."
}

# Prowlarr keeps the key it finds, so Shelfmark can know it before first start.
share_prowlarr_key() {
    local config="$CONFIG_DIR/prowlarr/config.xml"
    [ -f "$config" ] || install -m 600 -o "$PUID" -g "$PGID" /dev/stdin "$config" \
        <<< "<Config><ApiKey>$(openssl rand -hex 16)</ApiKey></Config>"
    env_set PROWLARR_API_KEY "$(sed -n 's:.*<ApiKey>\(.*\)</ApiKey>.*:\1:p' "$config")"
}

install_jellyfin_sso() {
    local plugins="$CONFIG_DIR/jellyfin/data/plugins"
    local settings="$plugins/configurations/Jellyfin.Plugin.SsoAuthentication.xml"
    mkdir -p "$plugins/configurations"

    if [ ! -d "$plugins/SSO_Authentication_$JELLYFIN_SSO_VERSION" ]; then
        local zip
        zip=$(mktemp)
        curl -fsSL "$JELLYFIN_SSO_URL" -o "$zip"
        sha256sum -c --quiet <<< "$JELLYFIN_SSO_SHA256  $zip" || die "jellyfin SSO plugin checksum mismatch"
        python3 -m zipfile -e "$zip" "$plugins"
        rm -f "$zip"
    fi

    # Written once: the plugin keeps its linked accounts in the same file.
    [ -f "$settings" ] || envsubst < services/jellyfin/sso.xml.tmpl > "$settings"
    chmod 600 "$settings"

    chown "$PUID:$PGID" "$CONFIG_DIR/jellyfin/data"
    chown -R "$PUID:$PGID" "$plugins"
    ok "jellyfin SSO plugin ready."
}

create_network() {
    docker network inspect proxy >/dev/null 2>&1 || docker network create proxy
    env_set PROXY_SUBNET "$(docker network inspect proxy -f '{{(index .IPAM.Config 0).Subnet}}')"
}


require_root
[ "${SUDO_USER:-root}" != root ] || die "run 'just up', not 'sudo just up'"

info "preparing..."
fill_env
load_env_exports
create_folders
create_certificate
setup_authelia
copy_settings
setup_qbittorrent
share_prowlarr_key
install_jellyfin_sso
create_network
