#!/usr/bin/env bash
# Prepara un server Ubuntu 24.04 per TwoSeats. Si lancia una volta sola, sul server, con sudo.
set -euo pipefail

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get -y upgrade
DEBIAN_FRONTEND=noninteractive apt-get -y install openjdk-21-jre-headless unattended-upgrades curl rsync

# Aggiornamenti di sicurezza automatici
dpkg-reconfigure -f noninteractive unattended-upgrades

# Utente senza login che fa girare il backend
id twoseats >/dev/null 2>&1 || useradd --system --home /opt/twoseats --shell /usr/sbin/nologin twoseats
mkdir -p /opt/twoseats/web
chown -R twoseats:twoseats /opt/twoseats

# cloudflared, dal repository ufficiale di Cloudflare
mkdir -p --mode=0755 /usr/share/keyrings
curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg -o /usr/share/keyrings/cloudflare-main.gpg
echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" \
  > /etc/apt/sources.list.d/cloudflared.list
apt-get update
apt-get -y install cloudflared

install -m 644 /tmp/twoseats.service /etc/systemd/system/twoseats.service
systemctl daemon-reload
systemctl enable twoseats
echo "Server pronto."
