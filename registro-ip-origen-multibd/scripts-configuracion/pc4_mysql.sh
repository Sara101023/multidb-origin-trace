#!/bin/bash
# Uso: sudo DB_PASS=... bash pc4_mysql.sh   — instala MySQL en PC4 (10.33.3.24)
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q mysql-server

cat > /etc/mysql/mysql.conf.d/zz-practica3.cnf <<EOF
[mysqld]
bind-address = 0.0.0.0
skip-name-resolve = ON
EOF
systemctl restart mysql

mysql <<EOF
CREATE DATABASE IF NOT EXISTS practica3;
CREATE USER IF NOT EXISTS 'practica'@'10.33.3.%' IDENTIFIED BY '${DB_PASS}';
ALTER USER 'practica'@'10.33.3.%' IDENTIFIED BY '${DB_PASS}';
GRANT SELECT, INSERT ON practica3.* TO 'practica'@'10.33.3.%';
USE practica3;
CREATE TABLE IF NOT EXISTS registros (
  id        INT AUTO_INCREMENT PRIMARY KEY,
  dato      VARCHAR(200) NOT NULL,
  usuario   VARCHAR(50),
  ip_origen VARCHAR(45),
  fecha     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
DROP TRIGGER IF EXISTS registros_ip;
CREATE TRIGGER registros_ip BEFORE INSERT ON registros FOR EACH ROW
  SET NEW.ip_origen = SUBSTRING_INDEX(USER(), '@', -1);
FLUSH PRIVILEGES;
EOF
echo "OK MySQL listo"
