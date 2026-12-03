#!/bin/bash
# Test de validation des services du Module 3 (à lancer depuis srv-sup)
set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo "=================================================="
echo "  Vérification de l'état attendu - Module 3"
echo "=================================================="

# 1. Vérification de Node Exporter sur srv-log
echo -n "[1/5] Node Exporter (port 9100 sur srv-log)... "
if curl -s http://10.0.0.20:9100/metrics | grep -q "node_cpu_seconds_total"; then
    echo -e "${GREEN}OK (métriques exposées)${NC}"
else
    echo -e "${RED}ÉCHEC : Node Exporter non accessible sur http://10.0.0.20:9100/metrics${NC}"
    exit 1
fi

# 2. Vérification de Prometheus NodePort sur K8s
echo -n "[2/5] Serveur Prometheus sur Kubernetes (10.0.0.20:30090)... "
PROM_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.20:30090/-/healthy || true)
if [ "$PROM_CODE" = "200" ]; then
    echo -e "${GREEN}OK (Prometheus healthy)${NC}"
else
    echo -e "${RED}ÉCHEC : Prometheus non joignable sur port 30090 (code $PROM_CODE)${NC}"
    exit 1
fi

# 3. Vérification de Grafana NodePort sur K8s
echo -n "[3/5] Tableau de bord Grafana sur Kubernetes (10.0.0.20:30300)... "
GRAF_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.20:30300/api/health || true)
if [ "$GRAF_CODE" = "200" ]; then
    echo -e "${GREEN}OK (Grafana API healthy)${NC}"
else
    echo -e "${RED}ÉCHEC : Grafana non joignable sur port 30300 (code $GRAF_CODE)${NC}"
    exit 1
fi

# 4. Vérification de l'API JSON-RPC Zabbix (utilisée par la datasource Grafana)
echo -n "[4/5] API JSON-RPC Zabbix sur srv-sup (10.0.0.10:8080/api_jsonrpc.php)... "
ZBX_API=$(curl -s -X POST -H 'Content-Type: application/json-rpc' \
    -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
    http://10.0.0.10:8080/api_jsonrpc.php || true)
if echo "$ZBX_API" | grep -q '"result"'; then
    echo -e "${GREEN}OK (${ZBX_API})${NC}"
else
    echo -e "${RED}ÉCHEC : API JSON-RPC Zabbix injoignable sur http://10.0.0.10:8080/api_jsonrpc.php${NC}"
    exit 1
fi

# 5. Vérification de l'analyse de logs JSON avec jq sur srv-log
echo -n "[5/5] Test du fichier de logs JSON et de jq sur srv-log... "
JQ_TEST=$(ssh -o StrictHostKeyChecking=no debian@10.0.0.20 "jq -r 'select(.level==\"ERROR\") | .service' /var/log/app.json | sort -u | tr '\n' ' '" 2>/dev/null || true)
if echo "$JQ_TEST" | grep -q "auth"; then
    echo -e "${GREEN}OK (Services en erreur identifiés : ${JQ_TEST})${NC}"
else
    echo -e "${RED}ÉCHEC : interrogation jq impossible sur /var/log/app.json${NC}"
    exit 1
fi

echo "=================================================="
echo -e "${GREEN}Validation Module 3 réussie !${NC}"
echo "=================================================="
