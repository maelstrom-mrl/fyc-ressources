#!/bin/bash
# Configuration autonome de srv-sup (10.0.0.10) à la fin du Module 2
# Déploie la pile Zabbix 7.0 LTS via Docker Compose
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : ce script doit être exécuté avec sudo." >&2
    exit 1
fi

ZABBIX_STACK_DIR="/opt/zabbix-stack"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo "")"
REPO_COMPOSE="${SCRIPT_DIR}/../../../ressources/docker-compose/zabbix-stack/docker-compose.yml"
REPO_ENV="${SCRIPT_DIR}/../../../ressources/docker-compose/zabbix-stack/.env.example"

echo "===> [srv-sup] Installation de Docker et Docker Compose (Debian 13)..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker.io docker-compose curl ca-certificates

systemctl enable --now docker

if id -u debian >/dev/null 2>&1; then
    usermod -aG docker debian
fi

echo "===> [srv-sup] Préparation de la pile Docker Compose Zabbix dans ${ZABBIX_STACK_DIR}..."
mkdir -p "$ZABBIX_STACK_DIR"

if [ -n "$SCRIPT_DIR" ] && [ -f "$REPO_COMPOSE" ]; then
    cp "$REPO_COMPOSE" "${ZABBIX_STACK_DIR}/docker-compose.yml"
    [ -f "${ZABBIX_STACK_DIR}/.env" ] || cp "$REPO_ENV" "${ZABBIX_STACK_DIR}/.env"
else
    cat << 'EOF' > "${ZABBIX_STACK_DIR}/docker-compose.yml"
services:
  postgres-server:
    image: postgres:16-alpine
    container_name: zabbix-postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-zabbix}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-zabbix_db_secret}
      POSTGRES_DB: ${POSTGRES_DB:-zabbix}
    volumes:
      - zabbix-db-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-zabbix} -d ${POSTGRES_DB:-zabbix}"]
      interval: 10s
      timeout: 5s
      retries: 10
      start_period: 15s
    mem_limit: 256m
    networks:
      - zabbix-net

  zabbix-server:
    image: zabbix/zabbix-server-pgsql:alpine-7.0-latest
    container_name: zabbix-server
    restart: unless-stopped
    ports:
      - "${ZBX_SERVER_PORT:-10051}:10051"
    environment:
      DB_SERVER_HOST: postgres-server
      POSTGRES_USER: ${POSTGRES_USER:-zabbix}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-zabbix_db_secret}
      POSTGRES_DB: ${POSTGRES_DB:-zabbix}
      ZBX_STARTPOLLERS: 3
      ZBX_STARTPINGERS: 1
      ZBX_STARTTRAPPERS: 2
      ZBX_CACHESIZE: 32M
      ZBX_HISTORYCACHESIZE: 16M
      ZBX_TRENDCACHESIZE: 4M
      ZBX_VALUECACHESIZE: 8M
    depends_on:
      postgres-server:
        condition: service_healthy
    mem_limit: 384m
    networks:
      - zabbix-net

  zabbix-web:
    image: zabbix/zabbix-web-nginx-pgsql:alpine-7.0-latest
    container_name: zabbix-web
    restart: unless-stopped
    ports:
      - "${ZBX_WEB_PORT:-8080}:8080"
    environment:
      ZBX_SERVER_HOST: zabbix-server
      ZBX_SERVER_NAME: "Supervision ESGI (srv-sup)"
      DB_SERVER_HOST: postgres-server
      POSTGRES_USER: ${POSTGRES_USER:-zabbix}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-zabbix_db_secret}
      POSTGRES_DB: ${POSTGRES_DB:-zabbix}
      PHP_TZ: ${PHP_TZ:-Europe/Paris}
    depends_on:
      postgres-server:
        condition: service_healthy
      zabbix-server:
        condition: service_started
    mem_limit: 256m
    networks:
      - zabbix-net

volumes:
  zabbix-db-data:

networks:
  zabbix-net:
    driver: bridge
EOF

    if [ ! -f "${ZABBIX_STACK_DIR}/.env" ]; then
        cat << 'EOF' > "${ZABBIX_STACK_DIR}/.env"
POSTGRES_USER=zabbix
POSTGRES_PASSWORD=zabbix_db_secret
POSTGRES_DB=zabbix
ZBX_SERVER_PORT=10051
ZBX_WEB_PORT=8080
PHP_TZ=Europe/Paris
EOF
    fi
fi

chmod 0600 "${ZABBIX_STACK_DIR}/.env"

echo "===> [srv-sup] Démarrage des conteneurs Zabbix 7.0 LTS..."
(cd "$ZABBIX_STACK_DIR" && docker compose up -d)

cat << 'EOF' > /usr/local/bin/zabbix_get
#!/bin/bash
exec docker exec zabbix-server zabbix_get "$@"
EOF
chmod 0755 /usr/local/bin/zabbix_get

echo "===> [srv-sup] Attente du démarrage de l'interface web (http://10.0.0.10:8080)..."
for _ in $(seq 1 24); do
    CODE=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8080/ || true)
    if [ "$CODE" = "200" ] || [ "$CODE" = "302" ]; then
        break
    fi
    sleep 5
done

echo "===> [srv-sup] État des conteneurs et ports d'écoute (10051 et 8080) :"
(cd "$ZABBIX_STACK_DIR" && docker compose ps)
ss -tulpn | grep -E '10051|8080' || true
echo "===> [srv-sup] Mise à niveau Module 2 terminée avec succès !"
