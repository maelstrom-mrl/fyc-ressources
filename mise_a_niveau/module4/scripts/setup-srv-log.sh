#!/bin/bash
# Configuration autonome de srv-log (10.0.0.20) à la fin du Module 4
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-log] Installation et configuration de Nginx..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx curl ca-certificates

cat << 'EOF' > /var/www/html/index.html
<!DOCTYPE html>
<html>
<head><title>Service Web srv-log</title></head>
<body>
  <h1>Service Web de Production - srv-log</h1>
  <p>Environnement supervisé et protégé par CrowdSec.</p>
</body>
</html>
EOF

systemctl restart nginx
systemctl enable nginx

echo "===> [srv-log] Dépôt officiel et installation de CrowdSec..."
if [ ! -f /etc/apt/sources.list.d/crowdsec_crowdsec.list ]; then
    curl -s https://install.crowdsec.net | sh
fi

DEBIAN_FRONTEND=noninteractive apt-get install -y -qq crowdsec crowdsec-nginx-bouncer

echo "===> [srv-log] Configuration dédiée de l'acquisition des logs Nginx dans acquis.d/nginx.yaml..."
mkdir -p /etc/crowdsec/acquis.d
cat << 'EOF' > /etc/crowdsec/acquis.d/nginx.yaml
filenames:
  - /var/log/nginx/access.log
  - /var/log/nginx/error.log
labels:
  type: nginx
EOF

echo "===> [srv-log] Installation des collections CrowdSec nginx et http-cve..."
cscli collections install crowdsecurity/nginx --force || true
cscli collections install crowdsecurity/http-cve --force || true

systemctl restart crowdsec
systemctl enable crowdsec
systemctl restart nginx

echo "===> [srv-log] Vérification des bouncers actifs :"
cscli bouncers list || true

echo "===> [srv-log] Mise à niveau Module 4 terminée avec succès !"
