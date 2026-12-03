# Mise à niveau — Module 3 : Observer (Prometheus, Grafana & Logs structurés)

Ce dossier permet de provisionner ou réaligner automatiquement les deux machines virtuelles du banc d'essai (`srv-sup` et `srv-log`) dans l'état exact attendu à la fin du **Module 3**.

Il est conçu pour :
1. Permettre aux étudiants ayant validé les acquis du Module 3 d'accéder directement au Module 4 (Sécurité périmétrique et WAF avec CrowdSec).
2. Fournir un environnement d'observabilité opérationnel avec Prometheus, Grafana, Node Exporter et l'analyse de journaux JSON avec `jq`.

---

## État cible appliqué à la fin du Module 3

| Machine | Composant | État configuré |
| :--- | :--- | :--- |
| **`srv-log`** (`10.0.0.20`) | Traitement de logs | Utilitaire `jq` installé, jeu de logs structurés `/var/log/app.json` présent |
| **`srv-log`** (`10.0.0.20`) | Node Exporter | Démon `prometheus-node-exporter` actif sur le port TCP 9100 de l'hôte |
| **`srv-log`** (`10.0.0.20`) | Prometheus sur K8s | Pod actif dans le namespace `monitoring`, scrape de Node Exporter, service NodePort 30090 |
| **`srv-log`** (`10.0.0.20`) | Grafana sur K8s | Pod actif dans le namespace `monitoring`, plugin Zabbix installé, service NodePort 30300 |
| **`srv-sup`** (`10.0.0.10`) | Intégration unifiée | Accès à Grafana (`http://10.0.0.20:30300`), sources de données Prometheus et Zabbix raccordées |

---

## Méthode 1 : Déploiement automatisé avec Ansible

```bash
ansible-playbook -i inventory.ini playbook.yml
```

---

## Méthode 2 : Scripts Bash autonomes

### Sur `srv-log` (10.0.0.20) :
```bash
sudo bash scripts/setup-srv-log.sh
```

### Sur `srv-sup` (10.0.0.10) :
```bash
sudo bash scripts/setup-srv-sup.sh
```

---

## Vérification du bon fonctionnement

Exécutez le script de contrôle depuis `srv-sup` :
```bash
bash scripts/verify.sh
```
Ce script interroge le endpoint `/metrics` de Node Exporter, valide l'accessibilité de Prometheus et Grafana, et teste le filtrage JSON avec `jq`.
