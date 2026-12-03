#!/bin/bash
# Configuration autonome de srv-log (10.0.0.20) à la fin du Module 2
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

echo "===> [srv-log] Installation de Docker, zabbix-agent2 (Debian 13) et stress-ng..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    docker.io containerd zabbix-agent2 stress-ng curl ca-certificates

systemctl enable --now docker
if id -u debian >/dev/null 2>&1; then
    usermod -aG docker debian
fi

echo "===> [srv-log] Configuration de zabbix-agent2..."
sed -i 's/^#\? *Server=.*/Server=10.0.0.10/' /etc/zabbix/zabbix_agent2.conf
sed -i 's/^#\? *ServerActive=.*/ServerActive=10.0.0.10/' /etc/zabbix/zabbix_agent2.conf
sed -i 's/^#\? *Hostname=.*/Hostname=srv-log/' /etc/zabbix/zabbix_agent2.conf

echo "===> [srv-log] Sondes personnalisées mémoire et disque (UserParameter)..."
cat << 'EOF' > /usr/local/bin/check_mem_used.sh
#!/bin/bash
awk '
  /MemTotal/     { total = $2 }
  /MemAvailable/ { avail = $2 }
  END { if (total > 0) printf "%.1f\n", ((total - avail) / total) * 100 }
' /proc/meminfo
EOF
chmod 0755 /usr/local/bin/check_mem_used.sh

cat << 'EOF' > /usr/local/bin/check_disk_used.sh
#!/bin/bash
TARGET="${1:-/}"
if ! df "$TARGET" >/dev/null 2>&1; then
  echo "Erreur : point de montage $TARGET introuvable" >&2
  exit 3
fi
df --output=pcent "$TARGET" | tail -n 1 | tr -d ' %'
EOF
chmod 0755 /usr/local/bin/check_disk_used.sh

rm -f /etc/zabbix/zabbix_agent2.d/custom_mem.conf
cat << 'EOF' > /etc/zabbix/zabbix_agent2.d/custom_probes.conf
# Sondes personnalisées du banc d'essai (Module 2 et Module 4)
UserParameter=custom.memory.used_pct,/usr/local/bin/check_mem_used.sh
UserParameter=custom.disk.used_pct[*],/usr/local/bin/check_disk_used.sh "$1"
EOF

systemctl restart zabbix-agent2
systemctl enable zabbix-agent2

echo "===> [srv-log] Installation de kind et kubectl..."
if [ ! -f /usr/local/bin/kind ]; then
    curl -Lo /usr/local/bin/kind https://kind.sigs.k8s.io/dl/v0.24.0/kind-linux-amd64
    chmod 0755 /usr/local/bin/kind
fi

if [ ! -f /usr/local/bin/kubectl ]; then
    curl -Lo /usr/local/bin/kubectl "https://dl.k8s.io/release/v1.31.0/bin/linux/amd64/kubectl"
    chmod 0755 /usr/local/bin/kubectl
fi

echo "===> [srv-log] Déploiement du cluster kind k8s-lab (API 10.0.0.20:6443 + NodePorts)..."
mkdir -p /opt/k8s-lab
if ! kind get clusters 2>/dev/null | grep -q "^k8s-lab$"; then
    cat << 'EOF' > /opt/k8s-lab/kind-config.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: k8s-lab
networking:
  apiServerAddress: "10.0.0.20"
  apiServerPort: 6443
nodes:
  - role: control-plane
    extraPortMappings:
      - containerPort: 30080
        hostPort: 30080
        listenAddress: "0.0.0.0"
        protocol: TCP
      - containerPort: 30300
        hostPort: 30300
        listenAddress: "0.0.0.0"
        protocol: TCP
      - containerPort: 30090
        hostPort: 30090
        listenAddress: "0.0.0.0"
        protocol: TCP
EOF
    kind create cluster --name k8s-lab --config /opt/k8s-lab/kind-config.yaml
fi

if id -u debian >/dev/null 2>&1 && [ -f /root/.kube/config ]; then
    mkdir -p /home/debian/.kube
    cp /root/.kube/config /home/debian/.kube/config
    chown -R debian:debian /home/debian/.kube
    chmod 0600 /home/debian/.kube/config
fi

echo "===> [srv-log] Déploiement du RBAC Zabbix (zabbix-read) et de l'application témoin web-nginx..."
KUBECONFIG=/root/.kube/config kubectl apply -f - << 'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: zabbix-monitoring
  namespace: default
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: zabbix-read
rules:
  - apiGroups: [""]
    resources: ["nodes", "nodes/proxy", "pods", "namespaces", "endpoints", "services", "events", "componentstatuses"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["apps"]
    resources: ["deployments", "replicasets", "daemonsets", "statefulsets"]
    verbs: ["get", "list", "watch"]
  - nonResourceURLs: ["/metrics", "/livez", "/readyz"]
    verbs: ["get"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: zabbix-monitoring-binding
subjects:
  - kind: ServiceAccount
    name: zabbix-monitoring
    namespace: default
roleRef:
  kind: ClusterRole
  name: zabbix-read
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: v1
kind: Secret
metadata:
  name: zabbix-monitoring-token
  namespace: default
  annotations:
    kubernetes.io/service-account.name: zabbix-monitoring
type: kubernetes.io/service-account-token
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-nginx
  namespace: default
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web-nginx
  template:
    metadata:
      labels:
        app: web-nginx
    spec:
      containers:
        - name: nginx
          image: nginx:alpine
          ports:
            - containerPort: 80
EOF

echo "===> [srv-log] Mise à niveau Module 2 terminée avec succès !"
