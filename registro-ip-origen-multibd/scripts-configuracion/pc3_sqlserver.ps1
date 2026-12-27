# PC3 · Windows Server 2022 + SQL Server Express (2022/2025, lo que entregue Microsoft) (10.33.3.23)
# Uso (como Administrator):  powershell -ExecutionPolicy Bypass -File pc3_sqlserver.ps1 -DbPass <contraseña>
param([Parameter(Mandatory=$true)][string]$DbPass)
$ErrorActionPreference = 'Stop'
$log = 'C:\practica3\pc3_setup.log'
New-Item -ItemType Directory -Force C:\practica3 | Out-Null
Start-Transcript -Path $log -Append

# --- Nombre del equipo y red de la práctica (2.ª tarjeta) ---
# Tarjeta 1 = NAT de VirtualBox ("...Adapter"), tarjeta 2 = práctica ("...Adapter #2")
$nicPractica = Get-NetAdapter | Where-Object InterfaceDescription -like '*#2' | Select-Object -First 1
if (-not $nicPractica) { $nicPractica = Get-NetAdapter -Name 'Practica3' }
Rename-NetAdapter -Name $nicPractica.Name -NewName 'Practica3' -ErrorAction SilentlyContinue
Get-NetIPAddress -InterfaceAlias 'Practica3' -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
# netsh funciona aunque la tarjeta aún no tenga cable (GNS3 la conecta después)
netsh interface ipv4 set address name="Practica3" static 10.33.3.23 255.255.255.0 | Out-Null
Set-NetConnectionProfile -InterfaceAlias 'Practica3' -NetworkCategory Private -ErrorAction SilentlyContinue

# Windows da 30 s para arrancar un servicio; en VMs lentas MongoDB/SQL Server tardan más
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name ServicesPipeTimeout -Value 180000 -Type DWord

# Ping y SQL Server permitidos en el firewall
New-NetFirewallRule -DisplayName 'Practica3 ICMPv4' -Protocol ICMPv4 -IcmpType 8 -Direction Inbound -Action Allow -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName 'Practica3 SQL Server 1433' -Protocol TCP -LocalPort 1433 -Direction Inbound -Action Allow -ErrorAction SilentlyContinue | Out-Null

# --- SQL Server 2022 Express (instancia por defecto, puerto 1433) ---
if (-not (Get-Service MSSQLSERVER -ErrorAction SilentlyContinue)) {
    $dl = 'C:\practica3\sql'
    New-Item -ItemType Directory -Force $dl | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Invoke-WebRequest 'https://go.microsoft.com/fwlink/p/?linkid=2216019' -OutFile "$dl\SQL2022-SSEI-Expr.exe" -UseBasicParsing
    Start-Process "$dl\SQL2022-SSEI-Expr.exe" -ArgumentList "/ACTION=Download /MEDIAPATH=$dl\media /MEDIATYPE=Core /QUIET" -Wait
    $pkg = Get-ChildItem "$dl\media" -Filter *.exe | Select-Object -First 1
    Start-Process $pkg.FullName -ArgumentList "/Q /X:$dl\setup" -Wait
    $args = '/Q /ACTION=Install /IACCEPTSQLSERVERLICENSETERMS /FEATURES=SQLEngine ' +
            '/INSTANCENAME=MSSQLSERVER /SECURITYMODE=SQL /SAPWD="' + $DbPass + '" ' +
            '/SQLSYSADMINACCOUNTS="BUILTIN\Administrators" /TCPENABLED=1 /UPDATEENABLED=0'
    $p = Start-Process "$dl\setup\SETUP.EXE" -ArgumentList $args -Wait -PassThru
    "SQL setup exit code: $($p.ExitCode)"
}

# TCP 1433 fijo
$inst = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL').MSSQLSERVER
$tcp = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\$inst\MSSQLServer\SuperSocketNetLib\Tcp"
Set-ItemProperty $tcp -Name Enabled -Value 1
Set-ItemProperty "$tcp\IPAll" -Name TcpPort -Value '1433'
Set-ItemProperty "$tcp\IPAll" -Name TcpDynamicPorts -Value ''
Restart-Service MSSQLSERVER -Force
"Instancia: $inst"

# --- Base de datos, usuario y tabla ---
$sqlcmd = Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter SQLCMD.EXE -ErrorAction SilentlyContinue | Select-Object -First 1
$tsql = @"
IF DB_ID('practica3') IS NULL CREATE DATABASE practica3;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name='practica')
  CREATE LOGIN practica WITH PASSWORD='$DbPass', CHECK_POLICY=OFF, DEFAULT_DATABASE=practica3;
ELSE
  ALTER LOGIN practica WITH PASSWORD='$DbPass';
GO
USE practica3;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name='practica')
  CREATE USER practica FOR LOGIN practica;
IF OBJECT_ID('dbo.registros') IS NULL
  CREATE TABLE dbo.registros (
    id        INT IDENTITY(1,1) PRIMARY KEY,
    dato      NVARCHAR(200) NOT NULL,
    usuario   NVARCHAR(50),
    ip_origen VARCHAR(45) DEFAULT CONVERT(VARCHAR(45), CONNECTIONPROPERTY('client_net_address')),
    fecha     DATETIME2 DEFAULT SYSDATETIME()
  );
GRANT SELECT, INSERT ON dbo.registros TO practica;
GO
"@
$tsql | Set-Content C:\practica3\init.sql -Encoding UTF8
& $sqlcmd.FullName -S localhost -E -C -b -i C:\practica3\init.sql
if ($LASTEXITCODE -ne 0) { throw "sqlcmd falló ($LASTEXITCODE)" }
"OK SQL Server listo"
Stop-Transcript
