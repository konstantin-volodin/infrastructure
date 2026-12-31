#!/bin/bash
# Provision the host: what the Ubuntu Server installer leaves undone.

set -Eeuo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

require_root

## ===== system update ====================
info "updating packages..."
apt-get update -q
apt-get upgrade -y -q
ok "system up to date."

## ===== disable sleep & suspend ====================
info "disabling sleep..."
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
ok "sleep and suspend disabled."

## ===== SSH ====================
info "hardening SSH..."
grep -qs '^[^#]' "$(getent passwd "$SUDO_USER" | cut -d: -f6)/.ssh/authorized_keys" \
    || die "no SSH key for $SUDO_USER, so you'd be locked out; run ssh-copy-id first."
# The first value sshd reads wins, so sort before cloud-init's 50-.
cat > /etc/ssh/sshd_config.d/10-hardening.conf << 'EOF'
# managed by prepare.sh
PasswordAuthentication no
PermitRootLogin no
EOF
systemctl reload ssh
ok "SSH hardened. password auth disabled."

## ===== fail2ban ====================
info "configuring fail2ban..."
apt-get install -y -q fail2ban
cat > /etc/fail2ban/jail.d/sshd.local << 'EOF'
[sshd]
enabled  = true
port     = ssh
maxretry = 5
findtime = 1h
bantime  = 24h
EOF
systemctl enable --now fail2ban
ok "fail2ban configured."

## ===== docker ====================
info "installing docker..."
apt-get install -y -q docker.io docker-compose-v2
systemctl enable docker
ok "docker $(docker --version | cut -d' ' -f3 | tr -d ',') installed."

## ===== tailscale ====================
info "connecting tailscale..."
command -v tailscale >/dev/null || curl -fsSL https://tailscale.com/install.sh | sh
tailscale status >/dev/null 2>&1 || tailscale up
ok "tailscale connected as $(tailscale ip -4)."

## ===== pihole - free port 53 ====================
info "freeing port 53 for Pi-hole..."
sed -i 's/#DNSStubListener=yes/DNSStubListener=no/' /etc/systemd/resolved.conf

# Nothing answers on 127.0.0.53 now. Point at real upstreams — resolving via
# Pi-hole would be circular, it needs DNS to pull its own image.
rm -f /etc/resolv.conf
cat > /etc/resolv.conf << 'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

systemctl restart systemd-resolved
ok "systemd-resolved stub listener disabled, host resolver pointed upstream."

## ===== firewall ====================
# Last, because it cuts off anyone not on tailscale.
info "closing everything but tailscale..."
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow in on tailscale0
# Ports published by docker skip the rules above, so they need their own.
cat >> /etc/ufw/after.rules << 'EOF'

*filter
:DOCKER-USER - [0:0]
-A DOCKER-USER ! -i tailscale0 -m conntrack --ctstate NEW -m conntrack --ctstate DNAT -j DROP
COMMIT
EOF
ufw --force enable
ok "firewall enabled. only tailscale gets in."

## ===== done ====================
echo ""
ok "host ready. reboot for funsies once setup is done."
