#!/bin/bash
# Configuration autonome de srv-log (10.0.0.20) à la fin du Module 1
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-log] Installation du démon snmpd et de rsyslog..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq snmpd rsyslog bsdutils

echo "===> [srv-log] Configuration du démon SNMP (UDP 161, rocommunity public 10.0.0.10)..."
cat << 'EOF' > /etc/snmp/snmpd.conf
agentAddress udp:161
rocommunity public 10.0.0.10
sysLocation    "Salle Serveur - Baie 1"
sysContact     "admin@lab.lan"
sysName        "srv-log"
EOF
chmod 0600 /etc/snmp/snmpd.conf

systemctl restart snmpd
systemctl enable snmpd

echo "===> [srv-log] Configuration du relais rsyslog vers srv-sup (10.0.0.10:514 TCP)..."
cat << 'EOF' > /etc/rsyslog.d/90-forward.conf
# Transfert de l'ensemble des flux vers srv-sup (10.0.0.10) en TCP
*.* action(type="omfwd" target="10.0.0.10" port="514" protocol="tcp")
EOF

systemctl restart rsyslog
systemctl enable rsyslog

echo "===> [srv-log] Vérification des services actifs :"
systemctl is-active snmpd rsyslog
echo "===> [srv-log] Mise à niveau Module 1 terminée avec succès !"
