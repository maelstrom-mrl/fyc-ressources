#!/bin/bash
# Test de validation des services du Module 1 (à lancer depuis srv-sup)
set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo "=================================================="
echo "  Vérification de l'état attendu - Module 1"
echo "=================================================="

# 1. Test du port rsyslog local sur srv-sup
echo -n "[1/3] Vérification du collecteur rsyslog (TCP 514 sur srv-sup)... "
if ss -tln | grep -q ':514 '; then
    echo -e "${GREEN}OK${NC}"
else
    echo -e "${RED}ÉCHEC : rsyslog n'écoute pas sur le port TCP 514${NC}"
    exit 1
fi

# 2. Test de l'interrogation SNMP vers srv-log
echo -n "[2/3] Interrogation SNMP vers srv-log (10.0.0.20:161)... "
SYSNAME=$(snmpget -v2c -c public -t 3 -r 1 10.0.0.20 1.3.6.1.2.1.1.5.0 2>/dev/null || true)
if echo "$SYSNAME" | grep -q "srv-log"; then
    echo -e "${GREEN}OK (${SYSNAME})${NC}"
else
    echo -e "${RED}ÉCHEC : impossible d'extraire sysName depuis 10.0.0.20 via SNMPv2c${NC}"
    exit 1
fi

# 3. Test de réception Syslog en temps réel
echo -n "[3/3] Émission et réception d'un événement Syslog distant... "
TEST_TOKEN="TOKEN-VERIF-$(date +%s)"
ssh -o StrictHostKeyChecking=no -o ConnectTimeout=3 debian@10.0.0.20 "logger -p local0.warn -t test-mod1 '$TEST_TOKEN'" 2>/dev/null || true
sleep 2

LOG_CHECK=false
if grep -q "$TEST_TOKEN" /var/log/remote-hosts.log 2>/dev/null; then
    LOG_CHECK=true
elif sudo -n grep -q "$TEST_TOKEN" /var/log/remote-hosts.log 2>/dev/null; then
    LOG_CHECK=true
fi

if [ "$LOG_CHECK" = true ]; then
    echo -e "${GREEN}OK : événement reçu dans /var/log/remote-hosts.log${NC}"
else
    echo -e "${RED}ÉCHEC : message de test non détecté dans /var/log/remote-hosts.log (vérifier le relais sur srv-log ou les droits de lecture)${NC}"
    exit 1
fi

echo "=================================================="
echo -e "${GREEN}Validation Module 1 réussie !${NC}"
echo "=================================================="
