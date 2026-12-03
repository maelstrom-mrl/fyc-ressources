#!/bin/bash
# Test de validation des services du Module 4 (à lancer depuis srv-sup)
set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo "=================================================="
echo "  Vérification de l'état attendu - Module 4"
echo "=================================================="

# 1. Vérification de l'accès web initial légitime
echo -n "[1/4] Accès web initial sur srv-log (http://10.0.0.20)... "
CODE_INITIAL=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.20/ || true)
if [ "$CODE_INITIAL" = "200" ]; then
    echo -e "${GREEN}OK (HTTP 200)${NC}"
else
    echo -e "${RED}ÉCHEC : serveur web inaccessible (code $CODE_INITIAL)${NC}"
    exit 1
fi

# 2. Vérification du démon CrowdSec sur srv-log
echo -n "[2/4] État du démon CrowdSec sur srv-log... "
CROWD_STATUS=$(ssh -o StrictHostKeyChecking=no debian@10.0.0.20 "systemctl is-active crowdsec" 2>/dev/null || true)
if [ "$CROWD_STATUS" = "active" ]; then
    echo -e "${GREEN}OK (actif)${NC}"
else
    echo -e "${RED}ÉCHEC : démon crowdsec inactif sur srv-log${NC}"
    exit 1
fi

# 3. Test de simulation d'attaque et vérification du blocage HTTP 403
echo -n "[3/4] Simulation d'un scan hostile et blocage L7 par CrowdSec... "
for i in $(seq 1 35); do
    curl -s -A "Nikto/2.1.6" "http://10.0.0.20/admin-probe-${i}.php" > /dev/null 2>&1 || true
done
sleep 3

DECISIONS=$(ssh -o StrictHostKeyChecking=no debian@10.0.0.20 "sudo cscli decisions list -o raw" 2>/dev/null || true)
CODE_BLOQUE=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.20/ || true)

if echo "$DECISIONS" | grep -q "10.0.0.10" && [ "$CODE_BLOQUE" = "403" ]; then
    echo -e "${GREEN}OK : IP 10.0.0.10 bannie et bloquée (HTTP 403)${NC}"
else
    echo -e "${RED}ÉCHEC : ban ou blocage HTTP 403 non constaté (code=$CODE_BLOQUE)${NC}"
    exit 1
fi

# 4. Nettoyage de la sanction de test (débannissement)
echo -n "[4/4] Purge de la décision de test (unban 10.0.0.10)... "
ssh -o StrictHostKeyChecking=no debian@10.0.0.20 "sudo cscli decisions delete --ip 10.0.0.10" > /dev/null 2>&1 || true
sleep 2

CODE_FINAL=$(curl -s -o /dev/null -w "%{http_code}" http://10.0.0.20/ || true)
if [ "$CODE_FINAL" = "200" ]; then
    echo -e "${GREEN}OK : accès rétabli (HTTP 200)${NC}"
else
    echo -e "${RED}ÉCHEC : code HTTP final inattendu ($CODE_FINAL)${NC}"
    exit 1
fi

echo "=================================================="
echo -e "${GREEN}Validation Module 4 réussie !${NC}"
echo "=================================================="
