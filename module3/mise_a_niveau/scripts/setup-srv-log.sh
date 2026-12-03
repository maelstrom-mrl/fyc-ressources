#!/bin/bash
# Configuration autonome de srv-log (10.0.0.20) à la fin du Module 3
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

if [ -f /root/.kube/config ]; then
    export KUBECONFIG=/root/.kube/config
elif [ -f /home/debian/.kube/config ]; then
    export KUBECONFIG=/home/debian/.kube/config
else
    echo "Erreur : aucun kubeconfig trouvé (/root/.kube/config ou /home/debian/.kube/config). Exécutez d'abord le Module 2." >&2
    exit 1
fi

echo "===> [srv-log] Installation de jq et de Node Exporter..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq jq prometheus-node-exporter curl

systemctl enable --now prometheus-node-exporter

echo "===> [srv-log] Création du jeu de logs structurés /var/log/app.json..."
cat << 'EOF' > /var/log/app.json
{"timestamp":"2026-11-21T10:00:01Z","level":"INFO","service":"auth","message":"Connexion reussie","code":200,"duration_ms":12}
{"timestamp":"2026-11-21T10:00:03Z","level":"ERROR","service":"paiement","message":"Timeout passerelle bancaire","code":504,"duration_ms":5002}
{"timestamp":"2026-11-21T10:00:05Z","level":"WARN","service":"auth","message":"Tentative avec mot de passe errone","code":401,"duration_ms":45}
{"timestamp":"2026-11-21T10:00:12Z","level":"ERROR","service":"auth","message":"Compte verrouille suite a 5 echecs","code":423,"duration_ms":8}
{"timestamp":"2026-11-21T10:00:15Z","level":"ERROR","service":"paiement","message":"Solde insuffisant","code":402,"duration_ms":120}
{"timestamp":"2026-11-21T10:00:28Z","level":"ERROR","service":"catalogue","message":"Base de donnees indisponible","code":500,"duration_ms":3012}
EOF

echo "===> [srv-log] Déploiement de Prometheus et Grafana sous Kubernetes (kind)..."
kubectl get namespace monitoring 2>/dev/null || kubectl create namespace monitoring

kubectl apply -f - << 'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: prometheus
  namespace: monitoring
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: prometheus-read
rules:
  - apiGroups: [""]
    resources: ["nodes", "nodes/proxy", "nodes/metrics", "services", "endpoints", "pods"]
    verbs: ["get", "list", "watch"]
  - nonResourceURLs: ["/metrics"]
    verbs: ["get"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: prometheus-read-binding
subjects:
  - kind: ServiceAccount
    name: prometheus
    namespace: monitoring
roleRef:
  kind: ClusterRole
  name: prometheus-read
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: prometheus-config
  namespace: monitoring
data:
  prometheus.yml: |
    global:
      scrape_interval: 15s
    scrape_configs:
      - job_name: 'prometheus'
        static_configs:
          - targets: ['localhost:9090']
      - job_name: 'node-exporter-host'
        static_configs:
          - targets: ['10.0.0.20:9100']
            labels:
              instance: 'srv-log'
      - job_name: 'kubernetes-nodes'
        scheme: https
        tls_config:
          ca_file: /var/run/secrets/kubernetes.io/serviceaccount/ca.crt
          insecure_skip_verify: true
        bearer_token_file: /var/run/secrets/kubernetes.io/serviceaccount/token
        kubernetes_sd_configs:
          - role: node
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prometheus
  namespace: monitoring
spec:
  replicas: 1
  selector:
    matchLabels:
      app: prometheus
  template:
    metadata:
      labels:
        app: prometheus
    spec:
      serviceAccountName: prometheus
      containers:
        - name: prometheus
          image: prom/prometheus:v2.54.0
          args: ["--config.file=/etc/prometheus/prometheus.yml", "--storage.tsdb.path=/prometheus", "--web.enable-lifecycle"]
          ports:
            - containerPort: 9090
          resources:
            requests:
              memory: "128Mi"
              cpu: "100m"
            limits:
              memory: "384Mi"
              cpu: "500m"
          volumeMounts:
            - name: config-volume
              mountPath: /etc/prometheus
            - name: storage-volume
              mountPath: /prometheus
      volumes:
        - name: config-volume
          configMap:
            name: prometheus-config
        - name: storage-volume
          emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: prometheus-service
  namespace: monitoring
spec:
  type: NodePort
  selector:
    app: prometheus
  ports:
    - port: 9090
      targetPort: 9090
      nodePort: 30090
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-datasources
  namespace: monitoring
data:
  datasources.yml: |
    apiVersion: 1
    datasources:
      - name: Prometheus
        type: prometheus
        access: proxy
        url: http://prometheus-service:9090
        isDefault: true
        editable: true
      - name: Zabbix
        type: alexanderzobnin-zabbix-datasource
        access: proxy
        url: http://10.0.0.10:8080/api_jsonrpc.php
        jsonData:
          authType: userPassword
          username: Admin
          trends: true
        secureJsonData:
          password: zabbix
        editable: true
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: grafana
  namespace: monitoring
spec:
  replicas: 1
  selector:
    matchLabels:
      app: grafana
  template:
    metadata:
      labels:
        app: grafana
    spec:
      containers:
        - name: grafana
          image: grafana/grafana:11.2.0
          ports:
            - containerPort: 3000
          env:
            - name: GF_SECURITY_ADMIN_USER
              value: "admin"
            - name: GF_SECURITY_ADMIN_PASSWORD
              value: "admin"
            - name: GF_USERS_ALLOW_SIGN_UP
              value: "false"
            - name: GF_INSTALL_PLUGINS
              value: "alexanderzobnin-zabbix-app"
          resources:
            requests:
              memory: "128Mi"
              cpu: "100m"
            limits:
              memory: "256Mi"
              cpu: "300m"
          volumeMounts:
            - name: grafana-storage
              mountPath: /var/lib/grafana
            - name: grafana-datasources
              mountPath: /etc/grafana/provisioning/datasources
      volumes:
        - name: grafana-storage
          emptyDir: {}
        - name: grafana-datasources
          configMap:
            name: grafana-datasources
---
apiVersion: v1
kind: Service
metadata:
  name: grafana-service
  namespace: monitoring
spec:
  type: NodePort
  selector:
    app: grafana
  ports:
    - port: 3000
      targetPort: 3000
      nodePort: 30300
EOF

echo "===> [srv-log] Attente du déploiement des pods monitoring..."
kubectl rollout status deployment/prometheus -n monitoring --timeout=120s
kubectl rollout status deployment/grafana -n monitoring --timeout=120s

echo "===> [srv-log] Mise à niveau Module 3 terminée avec succès !"
