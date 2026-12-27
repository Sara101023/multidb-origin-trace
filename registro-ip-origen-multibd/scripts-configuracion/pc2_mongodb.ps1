# PC2 · Windows Server 2022 + MongoDB 7.0 Community (10.33.3.22)
# Uso (como Administrator):  powershell -ExecutionPolicy Bypass -File pc2_mongodb.ps1
$ErrorActionPreference = 'Stop'
$log = 'C:\practica3\pc2_setup.log'
New-Item -ItemType Directory -Force C:\practica3 | Out-Null
Start-Transcript -Path $log -Append

# --- Red de la práctica (2.ª tarjeta) ---
# Tarjeta 1 = NAT de VirtualBox ("...Adapter"), tarjeta 2 = práctica ("...Adapter #2")
$nicPractica = Get-NetAdapter | Where-Object InterfaceDescription -like '*#2' | Select-Object -First 1
if (-not $nicPractica) { $nicPractica = Get-NetAdapter -Name 'Practica3' }
Rename-NetAdapter -Name $nicPractica.Name -NewName 'Practica3' -ErrorAction SilentlyContinue
Get-NetIPAddress -InterfaceAlias 'Practica3' -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
# netsh funciona aunque la tarjeta aún no tenga cable (GNS3 la conecta después)
netsh interface ipv4 set address name="Practica3" static 10.33.3.22 255.255.255.0 | Out-Null
Set-NetConnectionProfile -InterfaceAlias 'Practica3' -NetworkCategory Private -ErrorAction SilentlyContinue

# Windows da 30 s para arrancar un servicio; en VMs lentas MongoDB/SQL Server tardan más
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name ServicesPipeTimeout -Value 180000 -Type DWord

# Ping y MongoDB permitidos en el firewall
New-NetFirewallRule -DisplayName 'Practica3 ICMPv4' -Protocol ICMPv4 -IcmpType 8 -Direction Inbound -Action Allow -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName 'Practica3 MongoDB 27017' -Protocol TCP -LocalPort 27017 -Direction Inbound -Action Allow -ErrorAction SilentlyContinue | Out-Null

# Nombres de los equipos de la práctica
$hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
if (-not (Select-String -Path $hosts -Pattern 'pc2-mongodb' -Quiet)) {
    Add-Content $hosts @"

10.33.3.11 usuario1
10.33.3.12 usuario2
10.33.3.22 pc2-mongodb
10.33.3.23 pc3-sqlserver
10.33.3.24 pc4-mysql
10.33.3.25 pc5-postgresql
"@
}

# --- MongoDB 7.0 Community como servicio de Windows ---
if (-not (Get-Service MongoDB -ErrorAction SilentlyContinue)) {
    $msi = 'C:\practica3\mongodb-7.0.msi'
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Invoke-WebRequest 'https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-7.0.14-signed.msi' -OutFile $msi -UseBasicParsing
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /l*v C:\practica3\mongodb_msi.log ADDLOCAL=`"ServerService`" SHOULD_INSTALL_COMPASS=`"0`"" -Wait -PassThru
    "MongoDB MSI exit code: $($p.ExitCode)"
}

# Escuchar en todas las tarjetas (0.0.0.0): si se fija 10.33.3.22 y la tarjeta
# de GNS3 aún no está conectada al iniciar Windows, el servicio no arrancaría.
# El firewall solo abre el puerto 27017.
$cfg = Get-ChildItem 'C:\Program Files\MongoDB\Server' -Recurse -Filter mongod.cfg | Select-Object -First 1
(Get-Content $cfg.FullName) -replace '^\s*bindIp:.*', '  bindIp: 0.0.0.0' | Set-Content $cfg.FullName -Encoding ASCII
# Inicio retrasado y reinicio automático: en VMs lentas MongoDB tarda más que el límite de Windows
sc.exe config MongoDB start= delayed-auto | Out-Null
sc.exe failure MongoDB reset= 0 actions= restart/20000/restart/20000/restart/20000 | Out-Null
Stop-Service MongoDB -Force -ErrorAction SilentlyContinue
try { Start-Service MongoDB -ErrorAction Stop } catch { "Aviso: $($_.Exception.Message)" }
for ($i = 0; $i -lt 24; $i++) {
    if (Get-NetTCPConnection -LocalPort 27017 -State Listen -ErrorAction SilentlyContinue) { break }
    Start-Sleep 5
}
Get-NetTCPConnection -LocalPort 27017 -State Listen | Format-Table LocalAddress, LocalPort
"OK MongoDB listo en 10.33.3.22:27017"
Stop-Transcript
