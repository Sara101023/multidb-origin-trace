#!/bin/bash
# Uso: sudo DB_PASS=... bash cliente.sh <Nombre-cliente>  — instala el comando "registrar"
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q python3-venv iputils-ping netcat-openbsd
python3 -m venv /opt/registrar
/opt/registrar/bin/pip install -q --upgrade pip
/opt/registrar/bin/pip install -q pymongo pymysql psycopg2-binary pymssql
install -m 755 /tmp/registrar /usr/local/bin/registrar
cat > /etc/registrar.conf <<EOF
CLIENTE=$1
DB_USER=practica
DB_PASS=${DB_PASS}
EOF
chmod 644 /etc/registrar.conf
echo "OK cliente $1"
