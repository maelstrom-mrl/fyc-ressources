# Mise à niveau — Module 1 : Récupérer l'information (SNMP & Syslog)

Ce dossier permet de provisionner ou réaligner automatiquement les deux machines virtuelles du banc d'essai (`srv-sup` et `srv-log`) dans l'état exact attendu à la fin du **Module 1**.

Il est conçu pour :
1. Permettre aux étudiants ayant validé le test de positionnement de sauter le Module 1 et de démarrer directement le Module 2 avec un environnement prêt et testé.
2. Fournir un état de référence fonctionnel aux étudiants souhaitant vérifier ou dépanner leur configuration du TP 1.

---

## État cible appliqué à la fin du Module 1

| Machine | Composant | État configuré |
| :--- | :--- | :--- |
| **`srv-sup`** (`10.0.0.10`) | `rsyslog` | Écoute réseau TCP 514 active via le module `imtcp`<br>Règles `/etc/rsyslog.d/10-collecteur.conf` stockant les flux distants dans `/var/log/remote-hosts.log` |
| **`srv-sup`** (`10.0.0.10`) | Clients SNMP | Paquet `snmp` installé (`snmpget`, `snmpwalk`, `snmptranslate`) |
| **`srv-log`** (`10.0.0.20`) | Démon `snmpd` | Port UDP 161 actif, communauté `public` restreinte en lecture seule à `10.0.0.10`<br>Métadonnées de localisation et contact configurées |
| **`srv-log`** (`10.0.0.20`) | Relais `rsyslog` | Transfert continu de l'ensemble des journaux (`*.*`) vers `10.0.0.10:514` en TCP via le module `omfwd` |

---

## Méthode 1 : Déploiement automatisé avec Ansible (Recommandé)

Depuis votre poste de travail ou depuis `srv-sup` (si Ansible y est installé) :

```bash
# Vérification de la connectivité SSH
ansible all -i inventory.ini -m ping

# Application de la configuration
ansible-playbook -i inventory.ini playbook.yml
```

---

## Méthode 2 : Scripts Bash autonomes (sans Ansible)

Si vous n'avez pas Ansible configuré, exécutez directement les scripts shell sur chaque machine virtuelle :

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
sudo bash scripts/verify.sh
```
Ce script effectue une requête `snmpget` vers `srv-log`, émet un log de test avec `logger` et vérifie son arrivée en temps réel dans `/var/log/remote-hosts.log`.
