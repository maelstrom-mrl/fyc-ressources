#!/bin/bash
# Configuration autonome de srv-sup (10.0.0.10) à la fin du Module 1
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-sup] Installation des utilitaires SNMP et de rsyslog..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq rsyslog snmp curl

echo "===> [srv-sup] Configuration du collecteur central rsyslog (TCP 514)..."
cat << 'EOF' > /etc/rsyslog.d/10-collecteur.conf
# Module de réception TCP 514
module(load="imtcp")
input(type="imtcp" port="514")

# Stockage dédié des journaux issus des machines distantes (sans duplication locale)
if ($fromhost-ip != '127.0.0.1') then {
    action(type="omfile" file="/var/log/remote-hosts.log")
    stop
}
EOF

touch /var/log/remote-hosts.log
chmod 0640 /var/log/remote-hosts.log
chown root:adm /var/log/remote-hosts.log

systemctl restart rsyslog
systemctl enable rsyslog

echo "===> [srv-sup] Vérification du port TCP 514 :"
ss -tulpn | grep 514 || true
echo "===> [srv-sup] Mise à niveau Module 1 terminée avec succès !"
