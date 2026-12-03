# Ressources techniques pour les travaux pratiques

Ce répertoire regroupe les fichiers d'infrastructure comme code (*Infrastructure as Code* - IaC), les manifestes Kubernetes et la pile Docker Compose nécessaires au déploiement du banc d'essai et à la réalisation des travaux pratiques du cours **Supervision informatique moderne**.

---

## Arborescence

```text
ressources/
├── README.md                           # Le présent guide récapitulatif
├── kubernetes/                         # Déploiements sous Kubernetes (kind)
│   ├── kind-config.yaml                # Configuration du cluster local kind (exposition API)
│   ├── app-test/
│   │   └── nginx-deployment.yaml       # Charge applicative témoin (Nginx + Service)
│   ├── zabbix-rbac/
│   │   └── zabbix-monitoring-rbac.yaml # Droits RBAC et token persistant pour l'API Zabbix
│   └── monitoring/
│       ├── prometheus.yaml             # Pile Prometheus (ConfigMap, Déploiement, Service)
│       └── grafana.yaml                # Déploiement Grafana (avec plugin Zabbix) et Service
└── docker-compose/                     # Pile conteneurisée Zabbix
    └── zabbix-stack/                   # Plateforme Zabbix 7.0 LTS complète
        ├── docker-compose.yml
        └── .env.example
```

---

## 1. Déploiements Kubernetes (`kubernetes/`)

Ces manifestes sont principalement utilisés dans le [Module 2 (Supervision Kubernetes)](https://github.com/maelstrom-mrl/fyc-cours/blob/main/02-module2-superviser.md#supervision-dune-infrastructure-conteneurisée), le [TP 2](https://github.com/maelstrom-mrl/fyc-cours/blob/main/02-module2-superviser.md#travaux-pratiques-2-déploiement-et-exploitation-de-zabbix) et le [TP 3](https://github.com/maelstrom-mrl/fyc-cours/blob/main/03-module3-observer.md#travaux-pratiques-3-observabilité-et-tableaux-de-bord).

### Initialisation du cluster local kind
```bash
# Sur srv-log (10.0.0.20)
kind create cluster --name k8s-lab --config kubernetes/kind-config.yaml
```

### Déploiement de la charge applicative de test
```bash
kubectl apply -f kubernetes/app-test/nginx-deployment.yaml
```

### Configuration des accès Zabbix (RBAC)
```bash
kubectl apply -f kubernetes/zabbix-rbac/zabbix-monitoring-rbac.yaml

# Extraction du jeton JWT pour la macro {$KUBE.API.TOKEN} dans Zabbix
kubectl get secret zabbix-monitoring-token -n default -o jsonpath='{.data.token}' | base64 -d
```

### Déploiement de la stack d'observabilité (Module 3)
```bash
kubectl create namespace monitoring
kubectl apply -f kubernetes/monitoring/prometheus.yaml
kubectl apply -f kubernetes/monitoring/grafana.yaml
```

---

## 2. Pile Docker Compose (`docker-compose/`)

### Pile Zabbix 7.0 LTS (`docker-compose/zabbix-stack/`) — déploiement de référence du Module 2
Déploie sur `srv-sup` (`10.0.0.10`) PostgreSQL 16 Alpine, le serveur Zabbix 7.0 LTS et l'interface web Nginx/PHP (port 8080, API JSON-RPC sur `/api_jsonrpc.php`). L'agent Zabbix 2 est installé nativement sur la cible `srv-log` (`10.0.0.20`).
```bash
cd docker-compose/zabbix-stack
cp .env.example .env
docker compose up -d
```
- Interface web : `http://10.0.0.10:8080` (identifiants par défaut : `Admin` / `zabbix`).
- API JSON-RPC : `http://10.0.0.10:8080/api_jsonrpc.php`.
- Test d'interrogation d'un agent distant : `docker exec zabbix-server zabbix_get -s 10.0.0.20 -k agent.ping`.
