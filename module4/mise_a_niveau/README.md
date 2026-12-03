# Mise à niveau — Module 4 : Réagir (Webhooks, WAF & CrowdSec)

Ce dossier permet de provisionner ou réaligner automatiquement les deux machines virtuelles du banc d'essai (`srv-sup` et `srv-log`) dans l'état exact attendu à la fin du **Module 4**.

Il est conçu pour :
1. Permettre aux étudiants d'avoir une pile complète de réaction aux incidents (défense périmétrique active avec CrowdSec et notifications d'équipe via Webhook).
2. Vérifier le fonctionnement d'un scénario de blocage d'attaque en conditions réelles avant de passer l'évaluation finale.

---

## État cible appliqué à la fin du Module 4

| Machine | Composant | État configuré |
| :--- | :--- | :--- |
| **`srv-log`** (`10.0.0.20`) | Serveur web Nginx | Démon actif sur le port HTTP 80, page d'accueil `/var/www/html/index.html` opérationnelle |
| **`srv-log`** (`10.0.0.20`) | Moteur CrowdSec | Démon `crowdsec` actif, analyse continue des journaux `/var/log/nginx/access.log` et `error.log` |
| **`srv-log`** (`10.0.0.20`) | Bouncer Nginx | Module de remédiation L7 actif (`crowdsec-nginx-bouncer`) appliquant le blocage HTTP 403 |
| **`srv-log`** (`10.0.0.20`) | Scénarios de détection | Collections `crowdsecurity/nginx` et `crowdsecurity/http-cve` installées |
| **`srv-sup`** (`10.0.0.10`) | Outils de simulation | Paquets `curl`, `jq` et `ca-certificates` installés pour les tests de scan HTTP |
| **`srv-sup`** (`10.0.0.10`) | Alerte Webhook | Script de notification webhook JSON prêt pour raccordement Discord / Microsoft Teams |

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
Ce script vérifie l'accès web initial, simule un balayage de requêtes suspectes, constate la décision de bannissement prise par CrowdSec, vérifie le blocage HTTP 403, puis purge automatiquement la sanction (*unban*).
