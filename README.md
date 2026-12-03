# Supervision informatique moderne — Ressources techniques & mise à niveau du lab

Ce dépôt regroupe l'ensemble des fichiers d'infrastructure (manifestes Kubernetes, piles Docker Compose) ainsi que les scripts et playbooks Ansible de mise à niveau automatique du banc d'essai Debian 13 (`srv-sup` / `srv-log`).

## Contenu du dépôt

- **[`ressources/`](ressources/README.md)** : manifestes Kubernetes (`kind`, Nginx, RBAC Zabbix, Prometheus, Grafana) et pile Docker Compose Zabbix 7.0 LTS (`zabbix-stack`).
- **[`upgrade-lab.sh`](upgrade-lab.sh)** : script principal d'alignement automatique d'une VM sur la fin d'un module donné (1 à 4).
- **Playbooks et scripts de mise à niveau par module :**
  - [`module1/mise_a_niveau/`](module1/mise_a_niveau/README.md) : Fin Module 1 — SNMPv2c (`snmpd` UDP 161) et collecteur `rsyslog` TCP 514
  - [`module2/mise_a_niveau/`](module2/mise_a_niveau/README.md) : Fin Module 2 — Zabbix 7.0 LTS Docker Compose, agent 2, sondes et cluster `kind`
  - [`module3/mise_a_niveau/`](module3/mise_a_niveau/README.md) : Fin Module 3 — Logs JSON/`jq`, Node Exporter, Prometheus et Grafana sous Kubernetes
  - [`module4/mise_a_niveau/`](module4/mise_a_niveau/README.md) : Fin Module 4 — Reverse proxy Nginx protégé par CrowdSec + bouncer L7 et webhook d'alerte

## Utilisation rapide de `upgrade-lab.sh`

```bash
# Aligner srv-sup (10.0.0.10) sur la fin du module 2
sudo ./upgrade-lab.sh --server sup --module 2

# Aligner srv-log (10.0.0.20) sur la fin du module 3
sudo ./upgrade-lab.sh --server log --module 3
```

## Supports de cours

Les supports théoriques, énoncés de TP et quiz sont disponibles dans le dépôt dédié : **[maelstrom-mrl/fyc-cours](https://github.com/maelstrom-mrl/fyc-cours)**.
