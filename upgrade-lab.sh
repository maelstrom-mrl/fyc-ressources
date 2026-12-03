#!/bin/bash
# ==============================================================================
# upgrade-lab.sh - Script d'alignement et de mise à niveau du banc d'essai (FYC)
#
# Usage :
#   sudo ./upgrade-lab.sh --server <sup|log> --module <1|2|3|4>
#
# Permet de mettre à niveau automatiquement srv-sup ou srv-log à l'état attendu
# à la fin du module sélectionné (en appliquant les étapes de manière cumulative).
# Installe automatiquement Ansible via apt si nécessaire.
# ==============================================================================

set -euo pipefail

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

usage() {
    cat << EOF
${BOLD}Usage :${NC}
  sudo $0 --server <sup|log> --module <1|2|3|4>

${BOLD}Options :${NC}
  -s, --server <sup|log>    Machine cible à configurer :
                              - ${BOLD}sup${NC} (srv-sup / 10.0.0.10) : serveur de supervision
                              - ${BOLD}log${NC} (srv-log / 10.0.0.20) : machine cible supervisée
  -m, --module <1|2|3|4>    Niveau de fin de module visé :
                              - ${BOLD}1${NC} : Fin Module 1 (SNMPv2c + rsyslog TCP 514)
                              - ${BOLD}2${NC} : Fin Module 2 (Zabbix 7.0 Docker Compose + sondes + cluster kind)
                              - ${BOLD}3${NC} : Fin Module 3 (Prometheus + Grafana sur K8s + jq + logs JSON)
                              - ${BOLD}4${NC} : Fin Module 4 (Nginx + CrowdSec + bouncer L7 + webhooks)
  -h, --help                Affiche cette aide

${BOLD}Exemples :${NC}
  sudo $0 --server sup --module 2
  sudo $0 --server log --module 4
EOF
    exit 0
}

# Vérification d'aide préalable avant contrôle des privilèges
for arg in "$@"; do
    if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
        usage
    fi
done

# Vérification obligatoire des privilèges root (sudo)
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}${BOLD}Erreur : ce script doit être exécuté avec les privilèges d'administration (sudo).${NC}"
    echo -e "Exemple : ${BOLD}sudo $0 $*${NC}"
    exit 1
fi

# Détection de la racine du dépôt (compatible dépôt complet et dépôt ressources)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -d "$SCRIPT_DIR/mise_a_niveau/module1" ] || [ -f "$SCRIPT_DIR/AGENTS.md" ]; then
    REPO_ROOT="$SCRIPT_DIR"
elif [ -d "$SCRIPT_DIR/../mise_a_niveau/module1" ] || [ -f "$SCRIPT_DIR/../AGENTS.md" ]; then
    REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
else
    REPO_ROOT="$PWD"
fi

SERVER=""
MODULE=""

# Analyse des arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        -s|--server)
            if [[ $# -lt 2 ]] || [[ "$2" == -* ]]; then
                echo -e "${RED}Erreur : valeur manquante pour $1${NC}"
                exit 1
            fi
            SERVER="$2"
            shift 2
            ;;
        -m|--module)
            if [[ $# -lt 2 ]] || [[ "$2" == -* ]]; then
                echo -e "${RED}Erreur : valeur manquante pour $1${NC}"
                exit 1
            fi
            MODULE="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo -e "${RED}Option inconnue : $1${NC}"
            usage
            ;;
    esac
done

# Validation des paramètres
if [ -z "$SERVER" ] || [ -z "$MODULE" ]; then
    echo -e "${RED}Erreur : les paramètres --server et --module sont obligatoires.${NC}\n"
    usage
fi

case "$SERVER" in
    sup|srv-sup)
        SERVER_ROLE="superviseur"
        SERVER_NAME="srv-sup"
        SERVER_IP="10.0.0.10"
        SCRIPT_TYPE="srv-sup"
        ;;
    log|srv-log)
        SERVER_ROLE="cibles"
        SERVER_NAME="srv-log"
        SERVER_IP="10.0.0.20"
        SCRIPT_TYPE="srv-log"
        ;;
    *)
        echo -e "${RED}Erreur : valeur de serveur invalide '$SERVER'. Choisissez 'sup' ou 'log'.${NC}"
        exit 1
        ;;
esac

case "$MODULE" in
    1|2|3|4)
        TARGET_MODULE="$MODULE"
        ;;
    *)
        echo -e "${RED}Erreur : numéro de module invalide '$MODULE'. Choisissez entre 1 et 4.${NC}"
        exit 1
        ;;
esac

echo -e "${BLUE}=================================================================${NC}"
echo -e "${BOLD}  Supervision informatique moderne — Mise à niveau du banc d'essai${NC}"
echo -e "${BLUE}=================================================================${NC}"
echo -e "  Cible visée   : ${BOLD}${SERVER_NAME}${NC} (${SERVER_IP})"
echo -e "  Module requis : ${BOLD}Module ${TARGET_MODULE}${NC} (alignement cumulatif de 1 à ${TARGET_MODULE})"
echo -e "  Racine dépôt  : ${REPO_ROOT}"
echo -e "${BLUE}-----------------------------------------------------------------${NC}\n"

# 1. Vérification et installation automatique d'Ansible si absent
if ! command -v ansible-playbook >/dev/null 2>&1 || ! command -v ansible >/dev/null 2>&1; then
    echo -e "${YELLOW}===> [Prérequis] Ansible n'est pas installé sur cette machine.${NC}"
    echo -e "     Installation automatique du paquet ${BOLD}ansible${NC} via apt..."
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ansible python3-apt curl
    echo -e "     ${GREEN}Ansible et ses dépendances ont été installés avec succès.${NC}\n"
fi

CURRENT_HOST=$(hostname -s 2>/dev/null || echo "")

# Utilisateur non-root appelant (pour préserver les clés SSH /home/<user>/.ssh lors d'appels distants)
SSH_RUNNER="${SUDO_USER:-root}"

run_remote_cmd() {
    if [ "$SSH_RUNNER" != "root" ] && id "$SSH_RUNNER" >/dev/null 2>&1; then
        sudo -u "$SSH_RUNNER" "$@"
    else
        "$@"
    fi
}

# 2. Application cumulative des modules de 1 jusqu'à TARGET_MODULE
for (( m=1; m<=TARGET_MODULE; m++ )); do
    MOD_DIR="$REPO_ROOT/mise_a_niveau/module${m}"

    if [ ! -d "$MOD_DIR" ]; then
        echo -e "${RED}Erreur : répertoire introuvable pour le module ${m} ($MOD_DIR)${NC}"
        exit 1
    fi

    echo -e "${YELLOW}===> [Étape ${m}/${TARGET_MODULE}] Application de la configuration du Module ${m}...${NC}"

    ANSIBLE_SUCCESS=false

    # Exécution via Ansible
    if [ -f "$MOD_DIR/playbook.yml" ]; then
        echo -e "     Exécution du playbook Ansible pour le rôle : ${BOLD}${SERVER_ROLE}${NC}..."

        if [ "$CURRENT_HOST" = "$SERVER_NAME" ] || [ "$CURRENT_HOST" = "$SERVER" ]; then
            # Exécution locale directe sur la machine cible
            if ansible-playbook \
                -i "$MOD_DIR/inventory.ini" \
                "$MOD_DIR/playbook.yml" \
                --limit "$SERVER_ROLE" \
                --connection=local \
                -e "ansible_python_interpreter=/usr/bin/python3"; then
                ANSIBLE_SUCCESS=true
            fi
        else
            # Exécution réseau standard via SSH avec le contexte utilisateur d'origine
            if run_remote_cmd ansible-playbook \
                -i "$MOD_DIR/inventory.ini" \
                "$MOD_DIR/playbook.yml" \
                --limit "$SERVER_ROLE"; then
                ANSIBLE_SUCCESS=true
            fi
        fi

        if [ "$ANSIBLE_SUCCESS" = true ]; then
            echo -e "     ${GREEN}Module ${m} appliqué avec succès via Ansible.${NC}\n"
            continue
        else
            echo -e "     ${YELLOW}Ansible n'a pas pu terminer l'exécution, bascule vers le script direct...${NC}"
        fi
    fi

    # Fallback vers le script direct (local ou SSH)
    SETUP_SCRIPT="$MOD_DIR/scripts/setup-${SCRIPT_TYPE}.sh"
    if [ ! -f "$SETUP_SCRIPT" ]; then
        echo -e "${RED}Erreur : script introuvable ($SETUP_SCRIPT)${NC}"
        exit 1
    fi

    if [ "$CURRENT_HOST" = "$SERVER_NAME" ] || [ "$CURRENT_HOST" = "$SERVER" ]; then
        echo -e "     Exécution locale sur ${BOLD}${SERVER_NAME}${NC}..."
        bash "$SETUP_SCRIPT"
    else
        echo -e "     Exécution à distance sur ${BOLD}${SERVER_IP}${NC} via SSH..."
        run_remote_cmd ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "debian@${SERVER_IP}" "sudo bash -s" < "$SETUP_SCRIPT"
    fi

    echo -e "     ${GREEN}Module ${m} appliqué avec succès.${NC}\n"
done

echo -e "${BLUE}=================================================================${NC}"
echo -e "${GREEN}${BOLD}Alignement terminé !${NC}"
echo -e "La machine ${BOLD}${SERVER_NAME}${NC} est désormais à l'état attendu à la fin du ${BOLD}Module ${TARGET_MODULE}${NC}."
echo -e "${BLUE}=================================================================${NC}"
