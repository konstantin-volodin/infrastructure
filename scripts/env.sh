#!/bin/bash
# Syncs .env, generates secrets, bootstraps authelia, prepares the host.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

AUTHELIA_CONFIG="services/authelia/configuration.yml"
AUTHELIA_USERS_TMPL="services/authelia/users_database.yml.tmpl"

GENERATED_SECRETS=(
    DB_PASSWORD
    AUTHELIA_JWT_PASSWORD
    AUTHELIA_SESSION_SECRET
    AUTHELIA_STORAGE_ENCRYPTION_KEY
    AUTHELIA_OIDC_HMAC_SECRET
    IMMICH_OIDC_SECRET
    MEALIE_OIDC_SECRET
    ACTUAL_OIDC_SECRET
    JELLYFIN_OIDC_SECRET
    JELLYFIN_PASSWORD
    KAVITA_OIDC_SECRET
    KAVITA_PASSWORD
    HOLYARRS_PASSWORD
)

JELLYFIN_SSO_VERSION="1.0.0.5"
JELLYFIN_SSO_URL="https://github.com/voc0der/jellyfin-plugin-sso/releases/download/${JELLYFIN_SSO_VERSION}/SSO_Authentication_${JELLYFIN_SSO_VERSION}.zip"
JELLYFIN_SSO_SHA256="bb1871ea289b34c8ef242d76949f93a77f0ec0b1268086397bc275c4f9deb1ce"


## ===== env helpers =====

gen_secret() {
    env_has_value "$1" && return
    env_set "$1" "$(openssl rand -hex 64 | tr -d '\n')"
    ok "generated $1"
}

prompt_credential() {
    local key="$1" prompt="$2" secret="${3:-false}"
    env_has_value "$key" && return
    local value
    if [ "$secret" = true ]; then
        read -rsp "  ${prompt}: " value; echo
    else
        read -rp "  ${prompt}: " value
    fi
    env_set "$key" "$value"
    ok "$key set."
}

sync_env_from_example() {
    if [ ! -f "$ENV_FILE" ]; then
        info "creating ${ENV_FILE} from ${ENV_EXAMPLE}..."
        cp "$ENV_EXAMPLE" "$ENV_FILE"
        ok "${ENV_FILE} created."
        return
    fi
    info "syncing new variables from ${ENV_EXAMPLE}..."
    local added=0
    while IFS= read -r line; do
        local key="${line%%=*}"
        [ -z "$key" ]            && continue
        [[ "$key" == \#* ]]      && continue
        [ "$key" = "$line" ]     && continue
        grep -q "^${key}=" "$ENV_FILE" && continue
        echo "$line" >> "$ENV_FILE"
        added=$((added+1))
    done < "$ENV_EXAMPLE"
    ok "${ENV_FILE} synced (${added} new var(s))."
}


## ===== steps =====

prepare_env() {
    info "preparing environment..."
    sync_env_from_example

    HOST_IP=$(hostname -I | awk '{print $1}')
    env_set HOST_IP "$HOST_IP"
    ok "detected host IP: ${HOST_IP}"

    # The compose files read these; create_storage_tree chowns to them. One
    # source of truth, so "runs as" and "owns the files" cannot drift apart.
    env_set PUID "$REAL_UID"
    env_set PGID "$REAL_GID"
    ok "containers will run as ${REAL_USER} (${REAL_UID}:${REAL_GID})"

    if getent group render >/dev/null 2>&1; then
        local render_gid
        render_gid=$(getent group render | cut -d: -f3)
        env_set RENDER_GID "$render_gid"
        ok "detected render group GID: ${render_gid}"
    else
        warn "no 'render' group on host — Jellyfin HW transcoding may fail"
        env_set RENDER_GID "109"
    fi
}

generate_secrets() {
    info "checking generated secrets..."
    local key
    for key in "${GENERATED_SECRETS[@]}"; do gen_secret "$key"; done

    info "checking user credentials..."
    prompt_credential PROTONVPN_OPENVPN_USER "ProtonVPN OpenVPN username (from account.protonvpn.com/account#openvpn)"
    prompt_credential PROTONVPN_OPENVPN_PASSWORD "ProtonVPN OpenVPN password" true
}

seed_users_database() {
    [ -f "$AUTHELIA_USERS_DB" ] && return
    cp "$AUTHELIA_USERS_TMPL" "$AUTHELIA_USERS_DB"
    ok "users database seeded from template."
}

has_admin_password() { grep -Eq '^    password:[[:space:]]*[^[:space:]]+' "$AUTHELIA_USERS_DB"; }

ensure_admin_password() {
    local container="$1"
    has_admin_password && {
        ok "authelia admin password hash already exists."
        return
    }

    # Plaintext is held in this shell only; it never lands on disk.
    local password hash
    password=$(openssl rand -hex 24)
    hash=$(docker exec "$container" authelia crypto hash generate \
            --config /config/configuration.yml --password "$password" \
        | grep '^Digest:' | sed 's/^Digest: //')
    [ -n "$hash" ] || die "failed to generate authelia admin password hash"

    sed -i "s|^    password:.*|    password: '${hash}'|" "$AUTHELIA_USERS_DB"

    warn "authelia admin — record this now, the plaintext is not stored:"
    warn "  vox / ${password}"
    if [ -t 0 ]; then read -rp "  [?] press Enter once it is saved: "; fi
}

ensure_oidc_keys() {
    local container="$1"
    [ -f "$AUTHELIA_OIDC_KEY" ] && {
        ok "authelia OIDC keys already exist."
        return
    }

    docker exec "$container" authelia crypto pair rsa generate --directory /data/secrets > /dev/null
    mv "${AUTHELIA_STATE}/secrets/private.pem" "$AUTHELIA_OIDC_KEY"
    mv "${AUTHELIA_STATE}/secrets/public.pem"  "${AUTHELIA_STATE}/secrets/oidc.jwks.pub"
    ok "authelia OIDC keys generated."
}

setup_authelia() {
    # State paths depend on CONFIG_DIR, so they resolve here rather than at load.
    AUTHELIA_STATE="${CONFIG_DIR}/authelia"
    AUTHELIA_USERS_DB="${AUTHELIA_STATE}/users_database.yml"
    AUTHELIA_OIDC_KEY="${AUTHELIA_STATE}/secrets/oidc.jwks.key"

    [ -f "$AUTHELIA_USERS_TMPL" ] || die "missing $AUTHELIA_USERS_TMPL"
    seed_users_database

    if has_admin_password && [ -f "$AUTHELIA_OIDC_KEY" ]; then
        ok "authelia already bootstrapped."
        return
    fi

    info "bootstrapping authelia..."

    local container="temp-authelia-$$"
    docker run -d --rm \
        -v "${PWD}/${AUTHELIA_CONFIG}:/config/configuration.yml:ro" \
        -v "${AUTHELIA_STATE}:/data" \
        --name "$container" \
        authelia/authelia:latest sleep infinity > /dev/null
    # shellcheck disable=SC2064  # $container is local; expand it now
    trap "docker stop $container >/dev/null 2>&1 || true" EXIT

    ensure_admin_password "$container"
    ensure_oidc_keys     "$container"
}

generate_immich_config() {
    info "generating immich config..."
    envsubst < services/immich/immich.json.tmpl > "${CONFIG_DIR}/immich/immich.json"
    ok "immich config generated."
}

# Homepage needs a writable config dir, so the YAML is copied in, not mounted.
seed_homepage_config() {
    info "seeding homepage config..."
    local src dest
    while IFS= read -r -d '' src; do
        dest="${CONFIG_DIR}/homepage/${src#services/homepage/config/}"
        install -D -m 644 "$src" "$dest"
    done < <(git -c safe.directory='*' ls-files -z services/homepage/config)
    ok "homepage config seeded."
}

generate_ca_bundle() {
    local ca_dir="${CONFIG_DIR}/ca"
    if [ -f "${ca_dir}/combined-ca.crt" ]; then
        ok "combined CA bundle already exists."
        return
    fi

    info "generating internal CA cert..."
    openssl req -x509 -newkey rsa:4096 -sha256 -days 3650 -nodes \
        -keyout "${ca_dir}/internal-ca.key" \
        -out    "${ca_dir}/internal-ca.crt" \
        -subj "/CN=Void Internal CA"
    cat /etc/ssl/certs/ca-certificates.crt "${ca_dir}/internal-ca.crt" \
        > "${ca_dir}/combined-ca.crt"
    ok "combined CA bundle created."
}

create_storage_tree() {
    info "ensuring storage tree exists with correct ownership..."

    # Left root-owned — these run as root or their own baked-in UID (postgres
    # is 999); chowning them breaks startup.
    local root_dirs=(
        "$CONFIG_DIR/authelia/secrets"
        "$CONFIG_DIR/authelia/log"
        "$CONFIG_DIR/authelia-redis"
        "$CONFIG_DIR/caddy/data"
        "$CONFIG_DIR/caddy/config"
        "$CONFIG_DIR/ca"
        "$CONFIG_DIR/pihole"
        "$CONFIG_DIR/homepage"
        "$CONFIG_DIR/immich"
        "$CONFIG_DIR/immich-postgres"

        "$CACHE_DIR/immich-model-cache"
    )

    # Chown every run — a dir that arrived some other way keeps its old owner
    # and leaves the tree unwritable. Top level only; `just permissions` walks
    # the whole library.
    local dir
    while IFS= read -r dir; do
        mkdir -p "$dir"
        chown "$REAL_UID:$REAL_GID" "$dir"
    done < <(user_dirs)
    mkdir -p "${root_dirs[@]}"

    ok "storage tree ready."
}

configure_qbittorrent() {
    local qbit_conf_dir="${CONFIG_DIR}/qbittorrent/qBittorrent"
    local qbit_conf="${qbit_conf_dir}/qBittorrent.conf"

    info "configuring qbittorrent auth bypass..."
    mkdir -p "$qbit_conf_dir"
    chown -R "$REAL_UID:$REAL_GID" "$qbit_conf_dir"

    if [ ! -f "$qbit_conf" ]; then
        printf '[Preferences]\nWebUI\\LocalHostAuth=false\n' > "$qbit_conf"
        chown "$REAL_UID:$REAL_GID" "$qbit_conf"
    elif grep -q 'WebUI\\LocalHostAuth=' "$qbit_conf"; then
        sed -i 's|WebUI\\LocalHostAuth=.*|WebUI\\LocalHostAuth=false|' "$qbit_conf"
    else
        sed -i '/^\[Preferences\]/a WebUI\\LocalHostAuth=false' "$qbit_conf"
    fi
    ok "qbittorrent auth bypass configured."
}

# Copied rather than mounted: qbit-manage writes its own defaults back into the
# file, and nothing in a container may write into the repo. The copy is
# overwritten every run, so this file stays the one that matters.
seed_qbit_manage_config() {
    info "seeding qbit-manage config..."
    install -D -m 644 -o "$REAL_UID" -g "$REAL_GID" \
        services/media-automation/qbit-manage.yml \
        "${CONFIG_DIR}/qbit-manage/config.yml"
    ok "qbit-manage config seeded."
}

# Prowlarr keeps the key it finds, so Shelfmark can know it before first start.
share_prowlarr_key() {
    local config="${CONFIG_DIR}/prowlarr/config.xml"
    [ -f "$config" ] || install -m 600 -o "$REAL_UID" -g "$REAL_GID" /dev/stdin "$config" \
        <<< "<Config><ApiKey>$(openssl rand -hex 16)</ApiKey></Config>"
    env_set PROWLARR_API_KEY "$(sed -n 's:.*<ApiKey>\(.*\)</ApiKey>.*:\1:p' "$config")"
}

seed_holyarrs_password() {
    install -m 600 -o "$REAL_UID" -g "$REAL_GID" /dev/stdin \
        "${CONFIG_DIR}/holyarrs/owner-password" <<< "$HOLYARRS_PASSWORD"
}

install_jellyfin_sso() {
    local plugins="${CONFIG_DIR}/jellyfin/data/plugins"
    local settings="${plugins}/configurations/Jellyfin.Plugin.SsoAuthentication.xml"

    if [ ! -d "${plugins}/SSO_Authentication_${JELLYFIN_SSO_VERSION}" ]; then
        info "installing jellyfin SSO plugin ${JELLYFIN_SSO_VERSION}..."
        local zip
        zip=$(mktemp)
        curl -fsSL "$JELLYFIN_SSO_URL" -o "$zip"
        sha256sum -c --quiet <<< "${JELLYFIN_SSO_SHA256}  ${zip}" || die "jellyfin SSO plugin checksum mismatch"
        mkdir -p "$plugins"
        python3 -m zipfile -e "$zip" "$plugins"
        rm -f "$zip"
    fi

    # Seeded once: the plugin keeps its linked accounts in the same file.
    if [ ! -f "$settings" ]; then
        mkdir -p "${settings%/*}"
        envsubst < services/jellyfin/sso.xml.tmpl > "$settings"
    fi

    chown "$REAL_UID:$REAL_GID" "${CONFIG_DIR}/jellyfin/data"
    chown -R "$REAL_UID:$REAL_GID" "$plugins"
    ok "jellyfin SSO plugin ready."
}

create_docker_network() {
    docker network inspect proxy >/dev/null 2>&1 || docker network create proxy
    env_set PROXY_SUBNET "$(docker network inspect proxy -f '{{(index .IPAM.Config 0).Subnet}}')"
    ok "proxy network ready."
}

install_update_cron() {
    # Absolute path — cron's PATH is minimal.
    cat > /etc/cron.d/void-update << EOF
# managed by scripts/env.sh - nightly image pull + reconcile
0 4 * * * root cd ${ROOT_DIR} && /usr/bin/just update >> /var/log/void-update.log 2>&1
EOF
    chmod 644 /etc/cron.d/void-update
    ok "nightly update scheduled (04:00, log: /var/log/void-update.log)."
}

# The qbit-manage container schedules its own reaping now.
remove_reap_cron() {
    [ -e /etc/cron.d/void-reap ] || return 0
    rm -f /etc/cron.d/void-reap
    ok "removed the old host reap cron — qbit-manage schedules itself."
}


main() {
    require_root
    detect_real_user

    prepare_env
    generate_secrets
    load_env_exports

    # everything below writes into the storage roots
    create_storage_tree
    setup_authelia
    generate_immich_config
    seed_homepage_config
    generate_ca_bundle
    configure_qbittorrent
    seed_qbit_manage_config
    share_prowlarr_key
    seed_holyarrs_password
    install_jellyfin_sso

    create_docker_network
    install_update_cron
    remove_reap_cron
}

main "$@"
