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
cat > /etc/ssh/sshd_config << 'EOF'
# managed by prepare.sh
PasswordAuthentication no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
PermitRootLogin no
Subsystem sftp /usr/lib/openssh/sftp-server
EOF
systemctl reload ssh
ok "SSH hardened. password auth disabled."

## ===== UFW ====================
info "configuring firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow ssh      comment "SSH"
ufw allow 53/tcp   comment "DNS (Pi-hole)"
ufw allow 53/udp   comment "DNS (Pi-hole)"
ufw allow 80/tcp   comment "HTTP (Caddy)"
ufw allow 443/tcp  comment "HTTPS (Caddy)"
ufw --force enable
ok "firewall enabled. allowed: SSH, DNS, HTTP, HTTPS."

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

## ===== backup ====================
info "scheduling backups..."
apt-get install -y -q cron restic
echo "0 4 * * 0 root bash $ROOT_DIR/scripts/backup.sh 2>&1 | logger -t backup" > /etc/cron.d/backup
ok "backups run on Sundays at 04:00."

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

## ===== done ====================
echo ""
ok "host ready. reboot for funsies once setup is done."
