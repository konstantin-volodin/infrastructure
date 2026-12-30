#!/bin/bash
# Tests the VPN kill switch on the running stack: drops tun0 inside gluetun,
# probes for IPv4, DNS, hostname, and IPv6 leaks from qbittorrent, then restores.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

IP_CHECK_URL="https://api.ipify.org"
FAILED=0
TUNNEL_DROPPED=0

fail() {
    warn "$*"
    FAILED=1
}

tun0_is_up() {
    local link
    link=$(docker exec qbittorrent ip link show tun0 2>/dev/null || true)
    grep -q '[,<]UP[,>]' <<< "$link"
}

wait_healthy() {
    for _ in {1..60}; do
        [ "$(docker inspect -f '{{.State.Health.Status}}' gluetun 2>/dev/null || true)" = "healthy" ] && return
        sleep 2
    done
    return 1
}

TMP_DIR=""
restore() {
    local rc=$?
    [ -n "$TMP_DIR" ] && rm -rf "$TMP_DIR"
    if [ "$TUNNEL_DROPPED" -eq 1 ]; then
        info "restoring VPN tunnel..."
        if docker exec gluetun pidof openvpn >/dev/null 2>&1; then
            docker exec gluetun pkill -TERM openvpn || true
        else
            docker exec gluetun ip link set tun0 up 2>/dev/null || true
        fi
        if wait_healthy; then
            local restored_ip
            restored_ip=$(docker exec qbittorrent curl -fsS --max-time 10 "$IP_CHECK_URL" 2>/dev/null || true)
            if [ -n "$restored_ip" ] && [ "$restored_ip" != "$HOST_IP_PUB" ]; then
                ok "VPN restored ($restored_ip)."
            else
                warn "gluetun is healthy, but qbittorrent egress check failed (got: ${restored_ip:-none})."
                rc=1
            fi
        else
            warn "gluetun did not return to healthy within 120s."
            rc=1
        fi
    fi
    exit "$rc"
}

probe_dns() {
    docker exec qbittorrent python3 -c '
import socket
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.settimeout(4)
# Minimal DNS A query for example.com
query = (
    b"\x12\x34\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00"
    b"\x07example\x03com\x00\x00\x01\x00\x01"
)
s.sendto(query, ("1.1.1.1", 53))
s.recvfrom(512)
'
}

run_probe() {
    local name="$1" out="$2"
    shift 2
    if "$@" >/dev/null 2>&1; then
        echo "LEAK:$name" > "$out"
    else
        echo "BLOCKED:$name" > "$out"
    fi
}

require_root

# ===== pre-checks =====
info "checking VPN container wiring..."
for c in gluetun qbittorrent; do
    [ "$(docker inspect -f '{{.State.Running}}' "$c" 2>/dev/null || true)" = "true" ] \
        || die "$c is not running"
done

gluetun_id=$(docker inspect -f '{{.Id}}' gluetun)
qbt_net=$(docker inspect -f '{{.HostConfig.NetworkMode}}' qbittorrent)
[ "$qbt_net" = "container:$gluetun_id" ] \
    || die "qbittorrent network mode is '$qbt_net', expected 'container:$gluetun_id'"
ok "qbittorrent shares gluetun's network namespace."

# ===== baseline (VPN up) =====
info "checking baseline VPN state..."
tun0_is_up || die "tun0 is not UP before test"
ok "tun0 is UP."

iface=$(app_curl gluetun "http://localhost:8080/api/v2/app/preferences" | json current_network_interface)
[ "$iface" = "tun0" ] || fail "qbittorrent current_network_interface is '${iface:-empty}', expected 'tun0'"
[ "$iface" = "tun0" ] && ok "qbittorrent is bound to tun0."

output_rules=$(docker exec gluetun iptables -S OUTPUT)
grep -q '^-P OUTPUT DROP$' <<< "$output_rules" \
    && ok "gluetun OUTPUT policy is DROP." \
    || fail "gluetun iptables OUTPUT policy is not DROP"

HOST_IP_PUB=$(curl -fsS --max-time 10 "$IP_CHECK_URL") \
    || die "could not determine host public IP"
vpn_ip=$(docker exec qbittorrent curl -fsS --max-time 10 "$IP_CHECK_URL") \
    || die "could not determine qbittorrent egress IP while VPN is up"
[ -n "$vpn_ip" ] && [ "$vpn_ip" != "$HOST_IP_PUB" ] \
    || die "qbittorrent egress IP matches host IP (VPN is not active!)"
ok "qbittorrent egresses via VPN ($vpn_ip), not host IP."

# ===== kill-switch test (tunnel dropped) =====
trap restore EXIT

info "dropping tun0 to test kill switch..."
TUNNEL_DROPPED=1
docker exec gluetun ip link set tun0 down
if tun0_is_up; then
    die "tun0 is still UP after ip link set tun0 down"
fi
ok "tun0 is down."

TMP_DIR=$(mktemp -d)
run_probe "IPv4 HTTPS (1.1.1.1)" "$TMP_DIR/ipv4" \
    docker exec qbittorrent curl -fsS --max-time 4 https://1.1.1.1 &
run_probe "Hostname HTTPS (api.ipify.org)" "$TMP_DIR/host" \
    docker exec qbittorrent curl -fsS --max-time 4 "$IP_CHECK_URL" &
run_probe "UDP DNS (1.1.1.1:53)" "$TMP_DIR/dns" probe_dns &
run_probe "IPv6 HTTPS ([2606:4700:4700::1111])" "$TMP_DIR/ipv6" \
    docker exec qbittorrent curl -fsS -6 --max-time 4 "https://[2606:4700:4700::1111]" &
wait

for f in ipv4 host dns ipv6; do
    result=$(cat "$TMP_DIR/$f" 2>/dev/null || echo "ERROR:$f")
    case "$result" in
        BLOCKED:*) ok "blocked: ${result#BLOCKED:}" ;;
        LEAK:*)    fail "LEAKED: ${result#LEAK:}" ;;
        *)         fail "probe failed unexpectedly: $result" ;;
    esac
done
rm -rf "$TMP_DIR"
TMP_DIR=""

if tun0_is_up; then
    fail "tun0 came back UP during probes; re-run to confirm no leak while down"
fi

[ "$FAILED" -eq 0 ] || die "VPN kill-switch check failed (see warnings above)."
ok "all leak probes were blocked while tun0 was down."
