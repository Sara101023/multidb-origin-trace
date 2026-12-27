# Bases de datos en red con GNS3 · registro de la IP de origen

Práctica 3 (Parcial 3) de Redes: cuatro servidores de bases de datos, en Windows y Linux, conectados en una topología de **GNS3**. Dos clientes registran datos en ellos, y **cada servidor guarda la IP del cliente que envió el dato**, tomándola de la propia conexión de red.

🎬 **Video explicativo:** [`Video_Proyecto.mp4`](Video_Proyecto.mp4) (≈4 min, con narración y animaciones)

---

## Qué hace

| Equipo | IP | Sistema operativo | Base de datos | Puerto |
|---|---|---|---|---|
| Usuario 1 | 10.33.3.11 | Ubuntu 24.04 | — (cliente) | — |
| PC1 / Usuario 2 | 10.33.3.12 | Ubuntu 24.04 | — (cliente) | — |
| PC2 | 10.33.3.22 | Windows Server 2022 | MongoDB 7.0 | 27017 |
| PC3 | 10.33.3.23 | Windows Server 2022 | SQL Server Express | 1433 |
| PC4 | 10.33.3.24 | Ubuntu 24.04 | MySQL | 3306 |
| PC5 | 10.33.3.25 | Ubuntu 24.04 | PostgreSQL | 5432 |

- **Usuario 1** registra en **PC2 (MongoDB)** y **PC5 (PostgreSQL)**.
- **Usuario 2** registra en **PC3 (SQL Server)** y **PC4 (MySQL)**.
- Cada registro queda guardado con su **IP de origen**: 10.33.3.11 para Usuario 1 y 10.33.3.12 para Usuario 2.

## Topología

```mermaid
graph LR
    U2[PC1-Usuario-2<br/>10.33.3.12] --- SW1((SW1))
    PC2[(PC2 · MongoDB<br/>Windows · .22)] --- SW1
    PC3[(PC3 · SQL Server<br/>Windows · .23)] --- SW1
    SW1 --- S1{{Segmento1}} --- S2{{Segmento2}} --- SW2((SW2))
    U1[Usuario-1<br/>10.33.3.11] --- SW2
    SW2 --- S4{{SegmentoPC4}} --- SW3((SW3)) --- S5{{SegmentoPC5}}
    S4 --- PC4[(PC4 · MySQL<br/>Ubuntu · .24)]
    S5 --- PC5[(PC5 · PostgreSQL<br/>Ubuntu · .25)]
```

Todos los equipos están en la misma red, **10.33.3.0/24**, unidos por 3 switches y 4 segmentos Ethernet (las nubes del diagrama de GNS3). Cada equipo es una máquina virtual de VirtualBox que GNS3 enciende y conecta.

## Tema 1 · NAT: salida a Internet

Cada VM tiene **dos tarjetas de red**:

| Tarjeta | Interfaz (Linux) | Dirección | Para qué |
|---|---|---|---|
| 1 | `enp0s3` | 10.0.2.15 (DHCP) | **NAT de VirtualBox**: salida a Internet para instalar software |
| 2 | `enp0s8` | 10.33.3.x (fija) | **Red de la práctica**, conectada a los switches de GNS3 |

El NAT traduce la dirección privada 10.0.2.15 por la de la computadora anfitriona al salir a Internet, y hace la traducción inversa con la respuesta. Así, el tráfico de Internet no se mezcla con la red de la práctica.

Comprobación desde Usuario 1:

```bash
ip route            # default via 10.0.2.2 dev enp0s3  → sale por el NAT
ping -c 3 8.8.8.8   # 0% packet loss                   → hay salida a Internet
```

> En esta práctica el NAT lo hace **VirtualBox** en la tarjeta 1 de cada VM; la topología de GNS3 no tiene un nodo NAT.

## Tema 2 · Registro de la IP de origen

El cliente **solo envía el dato**. La IP la obtiene el **servidor** a partir de la conexión TCP, así que el cliente no puede inventarla.

| Base de datos | Cómo obtiene la IP del cliente |
|---|---|
| MongoDB | Comando `whatsmyuri`, que devuelve la IP:puerto de la conexión |
| PostgreSQL | Columna `ip_origen INET DEFAULT inet_client_addr()` |
| SQL Server | Columna con `DEFAULT CONNECTIONPROPERTY('client_net_address')` |
| MySQL | Trigger `BEFORE INSERT` con `SUBSTRING_INDEX(USER(), '@', -1)` |

Todas las bases usan la base `practica3`, la tabla (o colección) `registros` y el usuario `practica`, que solo tiene permisos de lectura e inserción.

## Demostración

**Desde Usuario 1:**
```bash
ping -c 3 10.33.3.22
registrar 2 "Hola desde Usuario 1"     # → PC2 MongoDB,    IP origen 10.33.3.11
registrar 5 "Hola desde Usuario 1"     # → PC5 PostgreSQL, IP origen 10.33.3.11
```

**Desde Usuario 2:**
```bash
registrar 3 "Hola desde Usuario 2"     # → PC3 SQL Server, IP origen 10.33.3.12
registrar 4 "Hola desde Usuario 2"     # → PC4 MySQL,      IP origen 10.33.3.12
```

**En cada servidor**, el comando `ver-registros` muestra la tabla con la columna `ip_origen`.

## Estructura del repositorio

```
├── Practica 3 - Parcial 3.gns3     # Proyecto de GNS3 (topología)
├── Video_Proyecto.mp4              # Video explicativo
├── Abrir la practica.txt           # Notas rápidas de uso
└── scripts-configuracion/
    ├── comun.sh                    # Linux: nombre del equipo e IP fija en la 2.ª tarjeta
    ├── pc4_mysql.sh                # PC4: MySQL, usuario, tabla y trigger de IP de origen
    ├── pc5_postgresql.sh           # PC5: PostgreSQL, pg_hba y tabla con inet_client_addr()
    ├── pc2_mongodb.ps1             # PC2: IP fija, firewall 27017 y MongoDB como servicio
    ├── pc3_sqlserver.ps1           # PC3: IP fija, firewall 1433, SQL Server Express, base y tabla
    ├── cliente.sh                  # Clientes: instala el comando "registrar"
    └── registrar                   # Cliente en Python (pymongo, pymssql, pymysql, psycopg2)
```

## Cómo reproducirla

Las máquinas virtuales **no están en el repositorio**: pesan decenas de GB. Se crean con los scripts:

1. **Crea en VirtualBox** 4 VMs Ubuntu 24.04 (Usuario1, Usuario2, PC4, PC5) y 2 VMs Windows Server 2022 (PC2, PC3). Cada una lleva:
   - tarjeta 1 en **NAT**;
   - tarjeta 2 en **"No conectado"** (la conecta GNS3);
   - las Windows, **2 CPUs**.
2. **En cada Linux:**
   ```bash
   sudo bash comun.sh <nombre> <ip>
   ```
   Por ejemplo: `sudo bash comun.sh usuario1 10.33.3.11`.
3. **En los servidores Linux:**
   ```bash
   sudo DB_PASS='<contraseña>' bash pc4_mysql.sh
   sudo DB_PASS='<contraseña>' bash pc5_postgresql.sh
   ```
4. **En los servidores Windows**, en PowerShell como administrador:
   ```powershell
   powershell -ExecutionPolicy Bypass -File pc2_mongodb.ps1
   powershell -ExecutionPolicy Bypass -File pc3_sqlserver.ps1 -DbPass '<contraseña>'
   ```
5. **En los clientes:** copia `registrar` a `/tmp` y ejecuta:
   ```bash
   sudo DB_PASS='<contraseña>' bash cliente.sh Usuario-1
   ```
6. **En GNS3:** abre `Practica 3 - Parcial 3.gns3` y pulsa **▶ Start all nodes**.

> Las contraseñas no están en el repositorio: cada script la recibe como parámetro.

## Problemas conocidos

- **Windows se queda en el logo al arrancar:** en equipos donde VirtualBox corre sobre Hyper-V, las VMs Windows con 1 sola CPU se cuelgan. Con **2 CPUs** arrancan en ~1 minuto.
- **Un servicio de base de datos no arranca en Windows:** el script sube el tiempo de espera de servicios a 180 s (`ServicesPipeTimeout`). Si aun así falla, ejecútalo a mano con `Start-Service MongoDB` o `Start-Service MSSQLSERVER`.
- **"Login incorrect" en Ubuntu con teclado latinoamericano:** configura la consola con `XKBLAYOUT="latam"` en `/etc/default/keyboard`.

## Tecnologías

GNS3 2.2 · VirtualBox 7.2 · Windows Server 2022 · Ubuntu 24.04 · MongoDB 7.0 · SQL Server Express · MySQL 8 · PostgreSQL 16 · Python 3
