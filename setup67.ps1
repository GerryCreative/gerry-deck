# Gerry Deck v7.5 - setup67: Spotify completo, voz Aria, modo nocturno, impresoras y control remoto
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/main/setup67.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/8807dbf69f45bbf5f776bfff41ff256f15f37bee'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v5.12'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

if (Test-Path 'E:\') {
  $deckRoot = 'E:\GerryDeck'
  New-Item -ItemType Directory -Force "$deckRoot\memoria" | Out-Null
  Write-Host 'Disco listo: E:\GerryDeck (sin borrar nada)' -ForegroundColor Green
} else {
  $deckRoot = $dir
  Write-Host 'Aviso: no veo el disco E:. El respaldo queda en la PC local.' -ForegroundColor Yellow
}

$script:AdbSerial = $null
function Invoke-NativeSafe($exe, $arguments) {
  if ($script:AdbSerial -and $arguments[0] -ne 'devices') { $arguments = @('-s',$script:AdbSerial) + $arguments }
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $output = & $exe @arguments 2>&1 | ForEach-Object { "$_" }
    return @{ Code = $LASTEXITCODE; Output = ($output -join "`n") }
  } catch {
    return @{ Code = 1; Output = "$($_.Exception.Message)" }
  } finally { $ErrorActionPreference = $prevEap }
}

# Respaldo previo: configuracion, camara, Bambu y errores quedan en PC/disco
# antes de cualquier reinstalacion por firma incompatible. No se borran datos.
$backupDir = Join-Path $deckRoot ("respaldo\setup67-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $backupDir | Out-Null
$backupFiles = @(
  "$dir\agent\config.json", "$dir\agent\camera-id.txt", "$dir\agent\bambu.json", "$dir\agent\spotify-auth.json",
  "$deckRoot\memoria\bambu.json", "$deckRoot\memoria\errores-deck.json",
  "$deckRoot\memoria\config.json", "$deckRoot\memoria\camera-id.txt"
)
foreach ($bf in $backupFiles) {
  if (Test-Path $bf) {
    $destName = ($bf -replace '[:\\]','_')
    Copy-Item $bf (Join-Path $backupDir $destName) -Force
  }
}
Write-Host "Respaldo de configuracion y camara: $backupDir" -ForegroundColor Green

# Detener el worker de voz anterior si sigue corriendo (ya no se usa).
Get-NetTCPConnection -LocalPort 8767 -State Listen -ErrorAction SilentlyContinue |
  Select-Object -ExpandProperty OwningProcess -Unique |
  ForEach-Object { if ($_ -ne $PID) { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue } }

New-Item -ItemType Directory -Force "$dir\agent" | Out-Null
Write-Host 'Descargando Gerry Deck v7.5...' -ForegroundColor Cyan
foreach ($f in @('index.html','ajustes.html')) {
  Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v7\.5') { throw 'La version descargada no es v7.5.' }
$agentText = Get-Content "$dir\agent\agent.ps1" -Raw
if ($agentText -notmatch 'Gerry Deck v7\.5') { throw 'El agente descargado no es v7.5.' }
Write-Host 'Version v7.5 descargada correctamente.' -ForegroundColor Green

Write-Host 'Descargando app v5.12 para el telefono...' -ForegroundColor Cyan
try { Invoke-WebRequest "$rel/gerry-deck.apk" -OutFile "$dir\gerry-deck.apk" -UseBasicParsing } catch { if (Test-Path "$dir\gerry-deck.apk") { Write-Host 'Aviso: no se pudo bajar el APK, uso el que ya tenias.' -ForegroundColor Yellow } else { throw } }
if (-not (Test-Path "$dir\gerry-deck.apk")) { throw 'No se descargo el APK v5.12.' }

$adb = $null
$adbCmd = Get-Command adb -ErrorAction SilentlyContinue
if ($adbCmd) { $adb = $adbCmd.Source }
if (-not $adb) {
  foreach ($candidate in @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe", "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe", 'C:\platform-tools\adb.exe')) {
    if (Test-Path $candidate) { $adb = $candidate; break }
  }
}
function Unpin-DeckApp {
  Write-Host 'Desanclando la app del deck para poder reinstalarla...' -ForegroundColor Yellow
  foreach ($cmd in @(
    @('shell','am','task','lock','stop'),
    @('shell','cmd','activity','task','lock','stop'),
    @('shell','settings','put','secure','lock_to_app_enabled','0'),
    @('shell','input','keyevent','3'),
    @('shell','am','force-stop','mx.gerrycreative.deck')
  )) {
    $r = Invoke-NativeSafe $adb $cmd
    if ($r.Output) { Write-Host $r.Output }
  }
  Start-Sleep -Seconds 1
}
function Install-DeckApk {
  $install = Invoke-NativeSafe $adb @('install','-r',"$dir\gerry-deck.apk")
  if ($install.Output) { Write-Host $install.Output }
  if ($install.Output -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE|signatures do not match') {
    Write-Host 'La app anterior tiene otra firma. Reinstalando con el respaldo ya guardado...' -ForegroundColor Yellow
    $uninstalled = $false
    for ($attempt = 1; $attempt -le 3 -and -not $uninstalled; $attempt++) {
      Unpin-DeckApp
      $uninstall = Invoke-NativeSafe $adb @('uninstall','mx.gerrycreative.deck')
      if ($uninstall.Output) { Write-Host $uninstall.Output }
      if ($uninstall.Output -match '(?m)^Success\s*$') { $uninstalled = $true; break }
      $pkgCheck = Invoke-NativeSafe $adb @('shell','pm','path','mx.gerrycreative.deck')
      if ($pkgCheck.Output -notmatch 'package:') { $uninstalled = $true; break }
      if ($uninstall.Output -match 'DELETE_FAILED_APP_PINNED|pinned') {
        Write-Host 'Android sigue marcando la app anclada. En el telefono: manten Atras + Recientes para desanclar, o Ajustes > Seguridad > Anclar pantalla > desactivar.' -ForegroundColor Yellow
        Write-Host 'Si el telefono pide confirmar desinstalar, acepta. Luego pulsa Enter aqui para reintentar.' -ForegroundColor Yellow
        [void](Read-Host 'Pulsa Enter cuando ya este desanclada')
      } else {
        Start-Sleep -Seconds 2
      }
    }
    if (-not $uninstalled) { throw "Android no dejo desinstalar la app anterior anclada. Detalle: $($uninstall.Output)" }
    $install = Invoke-NativeSafe $adb @('install',"$dir\gerry-deck.apk")
    if ($install.Output) { Write-Host $install.Output }
  }
  if ($install.Output -notmatch '(?m)^Success\s*$') {
    throw "Android no instalo la app del deck. Detalle: $($install.Output)"
  }
  $pkg = Invoke-NativeSafe $adb @('shell','pm','path','mx.gerrycreative.deck')
  if ($pkg.Output -notmatch 'package:') {
    throw "Android no confirma el paquete del deck instalado. Detalle: $($pkg.Output)"
  }
  Write-Host 'App del telefono instalada y confirmada.' -ForegroundColor Green
}
if ($adb) {
  $devOut = Invoke-NativeSafe $adb @('devices')
  $serials = @($devOut.Output -split "`n" | ForEach-Object { if ($_ -match '^(\S+)\s+device\s*$') { $Matches[1] } })
  if (-not $serials.Count) { $serials = @($null) }
  Write-Host "Dispositivos USB detectados: $($serials.Count) (telefono y tablet se actualizan los dos)" -ForegroundColor Cyan
  foreach ($serial in $serials) {
    $script:AdbSerial = $serial
    if ($serial) { Write-Host "Instalando en dispositivo $serial..." -ForegroundColor Cyan }
    Install-DeckApk
    $clearOne = Invoke-NativeSafe $adb @('shell','pm','clear','mx.gerrycreative.deck')
    $revOne = Invoke-NativeSafe $adb @('reverse','tcp:8766','tcp:8766')
  }
  $script:AdbSerial = $serials[0]
  foreach ($bf in $backupFiles) {
    $saved = Join-Path $backupDir (($bf -replace '[:\\]','_'))
    if ((Test-Path $saved) -and -not (Test-Path $bf)) {
      New-Item -ItemType Directory -Force (Split-Path -Parent $bf) | Out-Null
      Copy-Item $saved $bf -Force
    }
  }
  $clear = Invoke-NativeSafe $adb @('shell','pm','clear','mx.gerrycreative.deck')
  if ($clear.Output) { Write-Host $clear.Output }
  $reverse = Invoke-NativeSafe $adb @('reverse','tcp:8766','tcp:8766')
  if ($reverse.Code -ne 0) { Write-Host "Aviso adb reverse: $($reverse.Output)" -ForegroundColor Yellow }
} else {
  Write-Host 'Aviso: no encontre adb. El panel se actualiza solo; instala el APK v5.12 si hace falta.' -ForegroundColor Yellow
}

# Cerrar agente viejo sin tocar PhoneBox (8765)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match 'agent\.ps1' -and $_.ProcessId -ne $PID } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue |
  Select-Object -ExpandProperty OwningProcess -Unique |
  ForEach-Object { if ($_ -ne $PID) { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue } }
for ($i = 0; $i -lt 20; $i++) {
  if (-not (Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 500
}

# v7.5: permiso Windows para escuchar Wi-Fi LAN con token y firewall privado.
try {
  $wifiSetup = "netsh http delete urlacl url=http://+:8766/ | Out-Null; netsh http add urlacl url=http://+:8766/ user=BUILTIN\Users | Out-Null; if (-not (Get-NetFirewallRule -DisplayName 'Gerry Deck Wi-Fi 8766' -ErrorAction SilentlyContinue)) { New-NetFirewallRule -DisplayName 'Gerry Deck Wi-Fi 8766' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 8766 -Profile Private | Out-Null }"
  Start-Process powershell -Verb RunAs -WindowStyle Hidden -ArgumentList '-ExecutionPolicy','Bypass','-Command',$wifiSetup -Wait
} catch { Write-Host 'Aviso: no se pudo autorizar Wi-Fi; el deck seguira por USB.' -ForegroundColor Yellow }

Start-Process powershell -ArgumentList '-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"$dir\agent\agent.ps1"

$agentOk = $false
for ($i = 0; $i -lt 30; $i++) {
  try {
    $probe = Invoke-RestMethod 'http://127.0.0.1:8766/ping' -TimeoutSec 5
    if ($probe.version -ne '7.5') { throw "Agente en version $($probe.version), no 7.5." }
    $agentOk = $true; break
  } catch { Start-Sleep -Milliseconds 500 }
}
if (-not $agentOk) { throw 'El agente nuevo no respondio en /ping v7.5.' }
$served = Invoke-WebRequest "http://127.0.0.1:8766/?v=$v" -UseBasicParsing -TimeoutSec 10
if ($served.Content -notmatch 'Gerry Deck v7\.5') { throw 'El agente no esta sirviendo v7.5.' }
Write-Host 'Agente sirviendo v7.5 correctamente.' -ForegroundColor Green


# Arranque automatico + watchdog: si el agente se cae, revive solo y
# restablece adb reverse. Sin tocar PhoneBox (8765).
$watchdogPath = "$dir\agent\watchdog.ps1"
$watchdogBody = @'
$dir = "$env:LOCALAPPDATA\GerryDeck"
$alive = $false
try {
  $ping = Invoke-RestMethod 'http://127.0.0.1:8766/ping' -TimeoutSec 3
  if ($ping.ok) { $alive = $true }
} catch {}
if (-not $alive) {
  $listening = Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue
  if (-not $listening) {
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"$dir\agent\agent.ps1"
    Start-Sleep -Seconds 3
  }
}
$adb = $null
$adbCmd = Get-Command adb -ErrorAction SilentlyContinue
if ($adbCmd) { $adb = $adbCmd.Source }
if (-not $adb) {
  foreach ($candidate in @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe", 'C:\platform-tools\adb.exe')) {
    if (Test-Path $candidate) { $adb = $candidate; break }
  }
}
if ($adb) { & $adb reverse tcp:8766 tcp:8766 2>$null | Out-Null }
'@
Set-Content -Path $watchdogPath -Value $watchdogBody -Encoding ASCII
$autoOk = $false
try {
  $agentAction = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\agent\agent.ps1`""
  $logonTrigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
  $taskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Days 3650)
  Register-ScheduledTask -TaskName 'Gerry Deck Agent' -Action $agentAction -Trigger $logonTrigger -Settings $taskSettings -Force | Out-Null
  $watchAction = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$watchdogPath`""
  $watchTrigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Days 3650)
  Register-ScheduledTask -TaskName 'Gerry Deck Watchdog' -Action $watchAction -Trigger $watchTrigger -Settings $taskSettings -Force | Out-Null
  $autoOk = $true
  Write-Host 'Arranque automatico y watchdog del agente registrados.' -ForegroundColor Green
} catch {
  Write-Host "Aviso: no pude registrar tareas programadas ($($_.Exception.Message)). Uso carpeta de inicio." -ForegroundColor Yellow
}
if (-not $autoOk) {
  $startup = [Environment]::GetFolderPath('Startup')
  $cmd = "@echo off`r`nstart `"`" /min powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\agent\agent.ps1`"`r`n"
  Set-Content -Path (Join-Path $startup 'GerryDeckAgent.cmd') -Value $cmd -Encoding ASCII
  if (-not (Test-Path (Join-Path $startup 'GerryDeckAgent.cmd'))) { throw 'No pude registrar el arranque automatico del agente.' }
  Write-Host 'Arranque automatico registrado en la carpeta de inicio.' -ForegroundColor Green
}

if ($adb) {
  $devOut2 = Invoke-NativeSafe $adb @('devices')
  $serials2 = @($devOut2.Output -split "`n" | ForEach-Object { if ($_ -match '^(\S+)\s+device\s*$') { $Matches[1] } })
  foreach ($serial in $serials2) {
    $script:AdbSerial = $serial
    $reverse = Invoke-NativeSafe $adb @('reverse','tcp:8766','tcp:8766')
    $launch = Invoke-NativeSafe $adb @('shell','monkey','-p','mx.gerrycreative.deck','-c','android.intent.category.LAUNCHER','1')
    if ($launch.Output) { Write-Host $launch.Output }
  }
}
Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck v7.5 listo: Spotify completo con voz Aria y modo nocturno. Arriba del reloj debe decir Chimalhuacan, Gerry Deck v7.5 y USB o Wi-Fi. Errores guardados en E:\GerryDeck\memoria\errores-deck.json.' -ForegroundColor Green
