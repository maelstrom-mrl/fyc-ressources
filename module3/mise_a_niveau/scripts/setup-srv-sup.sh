#!/bin/bash
# Configuration autonome de srv-sup (10.0.0.10) pour le Module 3
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-sup] Installation des utilitaires jq et curl..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq jq curl

echo "===> [srv-sup] Configuration terminée pour le Module 3 !"
echo "Note : Grafana est accessible sur http://10.0.0.20:30300 (admin / admin)"
