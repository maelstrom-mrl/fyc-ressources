# Mise à niveau — Module 2 : Superviser (Zabbix & Kubernetes)

Ce dossier permet de provisionner ou réaligner automatiquement les deux machines virtuelles du banc d'essai (`srv-sup` et `srv-log`) dans l'état exact attendu à la fin du **Module 2**.

Il est conçu pour :
1. Permettre aux étudiants ayant validé les acquis du Module 2 d'accéder directement au Module 3 (Observabilité avec Prometheus et Grafana).
2. Restaurer une plateforme Zabbix Docker Compose fonctionnelle et un cluster Kubernetes local opérationnel en cas d'erreur de manipulation durant les TP.

---

## État cible appliqué à la fin du Module 2

| Machine | Composant | État configuré |
| :--- | :--- | :--- |
| **`srv-sup`** (`10.0.0.10`) | Docker & Docker Compose | Démon Docker actif, pile déployée dans `/opt/zabbix-stack` depuis [`ressources/docker-compose/zabbix-stack/`](../../ressources/docker-compose/zabbix-stack/docker-compose.yml) |
| **`srv-sup`** (`10.0.0.10`) | PostgreSQL 16 Alpine | Conteneur `zabbix-postgres` avec sonde de santé `pg_isready`, base `zabbix` (`zabbix` / `zabbix_db_secret`) |
| **`srv-sup`** (`10.0.0.10`) | Serveur Zabbix 7.0 LTS | Conteneur `zabbix-server` actif sur TCP 10051, schéma SQL initialisé automatiquement, wrapper `/usr/local/bin/zabbix_get` |
| **`srv-sup`** (`10.0.0.10`) | Interface web Zabbix | Conteneur `zabbix-web` exposant la console sur `http://10.0.0.10:8080` et l'API JSON-RPC sur `http://10.0.0.10:8080/api_jsonrpc.php` (`Admin` / `zabbix`) |
| **`srv-log`** (`10.0.0.20`) | Agent Zabbix 2 | Paquet natif Debian 13 `zabbix-agent2` actif sur TCP 10050, autorisant `10.0.0.10` |
| **`srv-log`** (`10.0.0.20`) | Sondes sur mesure | Scripts `/usr/local/bin/check_mem_used.sh` et `check_disk_used.sh`, clés `custom.memory.used_pct` et `custom.disk.used_pct[*]` dans `/etc/zabbix/zabbix_agent2.d/custom_probes.conf` |
| **`srv-log`** (`10.0.0.20`) | Moteur conteneurs | Démon Docker actif, binaires `kind` et `kubectl` installés dans `/usr/local/bin` |
| **`srv-log`** (`10.0.0.20`) | Cluster Kubernetes local | Cluster kind `k8s-lab` actif avec API sur `10.0.0.20:6443` et NodePorts `30080`, `30090`, `30300` |
| **`srv-log`** (`10.0.0.20`) | Objets K8s & RBAC | Déploiement `web-nginx` (2 répliques), `ServiceAccount` `zabbix-monitoring`, `ClusterRole` `zabbix-read` et secret `zabbix-monitoring-token` |

---

## Méthode 1 : Déploiement automatisé avec Ansible

```bash
# Vérification des hôtes
ansible all -i inventory.ini -m ping

# Lancement du playbook
ansible-playbook -i inventory.ini playbook.yml
```

---

## Méthode 2 : Scripts Bash autonomes

### Sur `srv-sup` (10.0.0.10) :
```bash
sudo bash scripts/setup-srv-sup.sh
```

### Sur `srv-log` (10.0.0.20) :
```bash
sudo bash scripts/setup-srv-log.sh
```

---

## Vérification du bon fonctionnement

Exécutez le script de contrôle depuis `srv-sup` :
```bash
bash scripts/verify.sh
```
Ce script vérifie les conteneurs Docker Compose Zabbix, l'accès web sur le port `8080`, les sondes personnalisées mémoire et disque via `zabbix_get`, ainsi que la disponibilité de l'API Kubernetes sur `srv-log`.
