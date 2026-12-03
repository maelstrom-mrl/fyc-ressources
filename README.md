# Supervision informatique moderne — Ressources techniques

Ce dépôt fournit les fichiers d'infrastructure (**Docker Compose** et **manifestes Kubernetes**) à utiliser au fil des travaux pratiques du cours **Supervision informatique moderne** (Master 1 ESGI), sur le banc d'essai Debian 13 (`srv-sup` en `10.0.0.10` et `srv-log` en `10.0.0.20`).

---

## 1. Ressources pour les travaux pratiques (`ressources/`)

Le dossier **[`ressources/`](ressources/README.md)** rassemble tous les fichiers à déployer pendant les ateliers :

| Catégorie | Fichier / dossier | Usage |
| :--- | :--- | :--- |
| **Docker Compose** | [`ressources/docker-compose/zabbix-stack/`](ressources/docker-compose/zabbix-stack/docker-compose.yml) | Pile Zabbix 7.0 LTS complète pour `srv-sup` (PostgreSQL 16, serveur `:10051`, interface web/API `:8080`) |
| **Kubernetes (`kind`)** | [`ressources/kubernetes/kind-config.yaml`](ressources/kubernetes/kind-config.yaml) | Initialisation du cluster local `k8s-lab` sur `srv-log` (API `:6443`, NodePorts `30080` / `30090` / `30300`) |
| **Kubernetes (App)** | [`ressources/kubernetes/app-test/nginx-deployment.yaml`](ressources/kubernetes/app-test/nginx-deployment.yaml) | Charge applicative témoin Nginx (2 répliques + Service NodePort) |
| **Kubernetes (RBAC)** | [`ressources/kubernetes/zabbix-rbac/zabbix-monitoring-rbac.yaml`](ressources/kubernetes/zabbix-rbac/zabbix-monitoring-rbac.yaml) | Compte de service et `ClusterRole` en lecture seule `zabbix-read` pour la supervision Zabbix |
| **Kubernetes (Observabilité)** | [`ressources/kubernetes/monitoring/prometheus.yaml`](ressources/kubernetes/monitoring/prometheus.yaml) | Déploiement Prometheus dans le namespace `monitoring` (NodePort `30090`) |
| **Kubernetes (Observabilité)** | [`ressources/kubernetes/monitoring/grafana.yaml`](ressources/kubernetes/monitoring/grafana.yaml) | Déploiement Grafana avec plugin Zabbix préinstallé (NodePort `30300`) |

Consultez **[`ressources/README.md`](ressources/README.md)** pour le détail complet des commandes de déploiement.

---

## 2. Mise à niveau automatisée du lab (ressource optionnelle)

Si vous souhaitez aligner rapidement vos machines virtuelles sur l'état attendu à la fin d'un module donné (par exemple pour rattraper un atelier ou repartir d'une base propre), le dépôt met également à disposition le script **[`upgrade-lab.sh`](upgrade-lab.sh)** et les playbooks/scripts rangés dans `mise_a_niveau/` :

```bash
# Aligner srv-sup (10.0.0.10) sur l'état de fin du module 2
sudo ./upgrade-lab.sh --server sup --module 2

# Aligner srv-log (10.0.0.20) sur l'état de fin du module 3
sudo ./upgrade-lab.sh --server log --module 3
```

### Paliers disponibles dans `mise_a_niveau/`

- **[`mise_a_niveau/module1/`](mise_a_niveau/module1/README.md)** : Fin Module 1 — SNMPv2c (`snmpd` UDP 161) et collecteur `rsyslog` TCP 514
- **[`mise_a_niveau/module2/`](mise_a_niveau/module2/README.md)** : Fin Module 2 — Zabbix 7.0 LTS Docker Compose, agent 2, sondes et cluster `kind`
- **[`mise_a_niveau/module3/`](mise_a_niveau/module3/README.md)** : Fin Module 3 — Logs JSON/`jq`, Node Exporter, Prometheus et Grafana sous Kubernetes
- **[`mise_a_niveau/module4/`](mise_a_niveau/module4/README.md)** : Fin Module 4 — Reverse proxy Nginx protégé par CrowdSec + bouncer L7 et webhook d'alerte
