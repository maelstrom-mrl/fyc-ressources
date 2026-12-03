# Ressources techniques pour les travaux pratiques

Ce répertoire regroupe les fichiers prêts à l'emploi nécessaires à la réalisation des travaux pratiques du cours **Supervision informatique moderne** (Master 1 ESGI) : pile **Docker Compose** (Zabbix 7.0 LTS) et **manifestes Kubernetes** (`kind`, charge applicative Nginx, RBAC Zabbix, Prometheus et Grafana).

---

## Arborescence

```text
ressources/
├── README.md                           # Le présent guide récapitulatif
├── docker-compose/                     # Pile conteneurisée Zabbix (srv-sup)
│   └── zabbix-stack/                   # Plateforme Zabbix 7.0 LTS complète
│       ├── docker-compose.yml
│       └── .env.example
└── kubernetes/                         # Manifestes Kubernetes pour kind (srv-log)
    ├── kind-config.yaml                # Configuration du cluster local kind (exposition API + NodePorts)
    ├── app-test/
    │   └── nginx-deployment.yaml       # Charge applicative témoin (Nginx + Service)
    ├── zabbix-rbac/
    │   └── zabbix-monitoring-rbac.yaml # Droits RBAC en lecture seule et jeton persistant pour Zabbix
    └── monitoring/
        ├── prometheus.yaml             # Pile Prometheus (RBAC, ConfigMap, Déploiement, Service :30090)
        └── grafana.yaml                # Déploiement Grafana (avec plugin Zabbix) et Service :30300
```

---

## 1. Pile Docker Compose (`docker-compose/`)

### Pile Zabbix 7.0 LTS (`docker-compose/zabbix-stack/`) — Module 2

Déploie sur **`srv-sup` (`10.0.0.10`)** PostgreSQL 16 Alpine, le serveur Zabbix 7.0 LTS (TCP `10051`) et l'interface web Nginx/PHP (TCP `8080`, API JSON-RPC sur `/api_jsonrpc.php`). L'agent Zabbix 2 est installé nativement sur **`srv-log` (`10.0.0.20`)**.

```bash
cd ressources/docker-compose/zabbix-stack
cp .env.example .env
docker compose up -d
```

- **Interface web :** `http://10.0.0.10:8080` (identifiants par défaut : `Admin` / `zabbix`)
- **API JSON-RPC :** `http://10.0.0.10:8080/api_jsonrpc.php`
- **Test d'interrogation d'un agent distant :** `docker exec zabbix-server zabbix_get -s 10.0.0.20 -k agent.ping`

---

## 2. Manifestes Kubernetes (`kubernetes/`)

Ces manifestes sont utilisés sur **`srv-log` (`10.0.0.20`)** dans le cadre des travaux pratiques des Modules 2 et 3.

### Initialisation du cluster local `kind` (Module 2)

```bash
kind create cluster --name k8s-lab --config ressources/kubernetes/kind-config.yaml
```

### Déploiement de la charge applicative de test (Module 2)

```bash
kubectl apply -f ressources/kubernetes/app-test/nginx-deployment.yaml
```

### Configuration des accès Zabbix en lecture seule (Module 2)

```bash
kubectl apply -f ressources/kubernetes/zabbix-rbac/zabbix-monitoring-rbac.yaml

# Extraction du jeton JWT pour la macro {$KUBE.API.TOKEN} dans Zabbix
kubectl get secret zabbix-monitoring-token -n default -o jsonpath='{.data.token}' | base64 -d
```

### Déploiement de la stack d'observabilité Prometheus & Grafana (Module 3)

```bash
kubectl create namespace monitoring
kubectl apply -f ressources/kubernetes/monitoring/prometheus.yaml
kubectl apply -f ressources/kubernetes/monitoring/grafana.yaml
```

- **Prometheus :** `http://10.0.0.20:30090`
- **Grafana :** `http://10.0.0.20:30300` (plugin Zabbix préinstallé automatiquement)
