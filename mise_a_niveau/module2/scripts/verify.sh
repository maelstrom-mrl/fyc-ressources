#!/bin/bash
# Test de validation des services du Module 2 (à lancer depuis srv-sup)
set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo "=================================================="
echo "  Vérification de l'état attendu - Module 2"
echo "=================================================="

# 1. Vérification des conteneurs Docker Compose et du port 10051
echo -n "[1/5] Pile Docker Compose Zabbix (conteneurs + TCP 10051)... "
RUNNING=$(docker ps --filter "name=zabbix-" --filter "status=running" --format "{{.Names}}" | wc -l || echo 0)
if [ "$RUNNING" -ge 3 ] && ss -tln | grep -q ':10051 '; then
    echo -e "${GREEN}OK (${RUNNING} conteneurs actifs)${NC}"
else
    echo -e "${RED}ÉCHEC : pile Zabbix incomplète (${RUNNING} conteneurs) ou port 10051 fermé${NC}"
    exit 1
fi

# 2. Vérification de l'interface web Nginx Zabbix
echo -n "[2/5] Interface web Zabbix (http://10.0.0.10:8080)... "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.10:8080/ || true)
if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "302" ]; then
    echo -e "${GREEN}OK (HTTP $HTTP_CODE)${NC}"
else
    echo -e "${RED}ÉCHEC : interface web inaccessible sur http://10.0.0.10:8080 (code $HTTP_CODE)${NC}"
    exit 1
fi

# 3. Interrogation de la sonde mémoire personnalisée sur srv-log
echo -n "[3/5] Sonde mémoire custom.memory.used_pct sur srv-log (10.0.0.20:10050)... "
MEM_VAL=$(docker exec zabbix-server zabbix_get -s 10.0.0.20 -k custom.memory.used_pct 2>/dev/null || true)
if [ -n "$MEM_VAL" ] && ! echo "$MEM_VAL" | grep -q "ZBX_NOTSUPPORTED"; then
    echo -e "${GREEN}OK ($MEM_VAL %)${NC}"
else
    echo -e "${RED}ÉCHEC : zabbix_get impossible pour custom.memory.used_pct (${MEM_VAL})${NC}"
    exit 1
fi

# 4. Interrogation de la sonde disque paramétrée sur srv-log
echo -n "[4/5] Sonde disque custom.disk.used_pct[/var/log] sur srv-log... "
DISK_VAL=$(docker exec zabbix-server zabbix_get -s 10.0.0.20 -k 'custom.disk.used_pct[/var/log]' 2>/dev/null || true)
if [ -n "$DISK_VAL" ] && ! echo "$DISK_VAL" | grep -q "ZBX_NOTSUPPORTED"; then
    echo -e "${GREEN}OK ($DISK_VAL %)${NC}"
else
    echo -e "${RED}ÉCHEC : zabbix_get impossible pour custom.disk.used_pct[/var/log] (${DISK_VAL})${NC}"
    exit 1
fi

# 5. Vérification de l'API Kubernetes sur srv-log
echo -n "[5/5] Accès API Kubernetes sur srv-log (10.0.0.20:6443)... "
K8S_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" https://10.0.0.20:6443/livez || true)
if [ "$K8S_CODE" = "200" ] || [ "$K8S_CODE" = "401" ]; then
    echo -e "${GREEN}OK (API Server actif, code $K8S_CODE)${NC}"
else
    echo -e "${RED}ÉCHEC : API Kubernetes inaccessible sur https://10.0.0.20:6443${NC}"
    exit 1
fi

echo "=================================================="
echo -e "${GREEN}Validation Module 2 réussie !${NC}"
echo "=================================================="
