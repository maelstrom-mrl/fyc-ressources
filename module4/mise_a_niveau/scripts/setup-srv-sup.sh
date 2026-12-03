#!/bin/bash
# Configuration autonome de srv-sup (10.0.0.10) pour le Module 4
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-sup] Installation des outils de test HTTP et webhooks (curl, jq)..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl jq ca-certificates

echo "===> [srv-sup] Création du script utilitaire send_discord_alert.sh..."
cat << 'EOF' > /usr/local/bin/send_discord_alert.sh
#!/bin/bash
set -euo pipefail
WEBHOOK_URL="${1:-}"
MESSAGE="${2:-[SUPERVISION] Alerte de test émise depuis srv-sup.}"
if [ -z "$WEBHOOK_URL" ]; then
    echo "Usage: $0 <URL_WEBHOOK_DISCORD> [MESSAGE]"
    exit 1
fi
PAYLOAD=$(jq -n --arg content "$MESSAGE" '{content: $content}')
curl -fsS -H "Content-Type: application/json" -X POST -d "$PAYLOAD" "$WEBHOOK_URL"
echo ""
EOF
chmod 0755 /usr/local/bin/send_discord_alert.sh

echo "===> [srv-sup] Mise à niveau Module 4 terminée avec succès !"
