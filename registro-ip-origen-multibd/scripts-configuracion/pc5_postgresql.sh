#!/bin/bash
# Uso: sudo DB_PASS=... bash pc5_postgresql.sh   — instala PostgreSQL en PC5 (10.33.3.25)
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q postgresql

CONF=$(ls -d /etc/postgresql/*/main | sort -V | tail -1)
sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" "$CONF/postgresql.conf"
grep -q "practica3" "$CONF/pg_hba.conf" || \
  echo "host practica3 practica 10.33.3.0/24 scram-sha-256" >> "$CONF/pg_hba.conf"
systemctl restart postgresql

sudo -u postgres psql -v ON_ERROR_STOP=1 <<EOF
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='practica') THEN
    CREATE ROLE practica LOGIN;
  END IF;
END \$\$;
ALTER ROLE practica PASSWORD '${DB_PASS}';
SELECT 'CREATE DATABASE practica3' WHERE NOT EXISTS
  (SELECT FROM pg_database WHERE datname='practica3')\gexec
EOF
sudo -u postgres psql -v ON_ERROR_STOP=1 -d practica3 <<EOF
CREATE TABLE IF NOT EXISTS registros (
  id        SERIAL PRIMARY KEY,
  dato      VARCHAR(200) NOT NULL,
  usuario   VARCHAR(50),
  ip_origen INET DEFAULT inet_client_addr(),
  fecha     TIMESTAMP DEFAULT now()
);
GRANT CONNECT ON DATABASE practica3 TO practica;
GRANT SELECT, INSERT ON registros TO practica;
GRANT USAGE ON SEQUENCE registros_id_seq TO practica;
EOF
echo "OK PostgreSQL listo"
