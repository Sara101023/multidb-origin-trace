#!/bin/bash
# Uso: sudo bash comun.sh <hostname> <ip-en-10.33.3.0/24>
# Deja el equipo con su nombre y su IP fija en la red de la práctica (2.ª tarjeta).
set -euo pipefail
NOMBRE="$1"; IP="$2"

hostnamectl set-hostname "$NOMBRE"
sed -i "s/^127\.0\.1\.1.*/127.0.1.1 $NOMBRE/" /etc/hosts
grep -q "^127.0.1.1" /etc/hosts || echo "127.0.1.1 $NOMBRE" >> /etc/hosts

# Identidad única tras clonar
rm -f /etc/machine-id /var/lib/dbus/machine-id
systemd-machine-id-setup >/dev/null
rm -f /etc/ssh/ssh_host_*
ssh-keygen -A >/dev/null

# Red: tarjeta 1 = NAT de VirtualBox (internet/administración), tarjeta 2 = red de la práctica
IF1=$(ls /sys/class/net | grep -E '^en' | sort | sed -n 1p)
IF2=$(ls /sys/class/net | grep -E '^en' | sort | sed -n 2p)
rm -f /etc/netplan/*.yaml
cat > /etc/netplan/01-practica3.yaml <<EOF
network:
  version: 2
  ethernets:
    $IF1:
      dhcp4: true
      optional: true
    $IF2:
      dhcp4: false
      optional: true
      addresses: [$IP/24]
EOF
chmod 600 /etc/netplan/01-practica3.yaml
cat >> /etc/hosts <<EOF
10.33.3.11 usuario1
10.33.3.12 usuario2
10.33.3.22 pc2-mongodb
10.33.3.23 pc3-sqlserver
10.33.3.24 pc4-mysql
10.33.3.25 pc5-postgresql
EOF
netplan apply || true
echo "OK comun $NOMBRE $IP ($IF1 NAT, $IF2 práctica)"
