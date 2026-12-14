# Gerry Deck v6.1 - setup51: sin Muse, firma APK y respaldo
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/main/setup51.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/cf5b665bde52fd6fdd4b6e247152647911780a3d'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v5.7'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

if (Test-Path 'E:\') {
  $deckRoot = 'E:\GerryDeck'
  New-Item -ItemType Directory -Force "$deckRoot\memoria" | Out-Null
  Write-Host 'Disco listo: E:\GerryDeck (sin borrar nada)' -ForegroundColor Green
} else {
  $deckRoot = $dir
  Write-Host 'Aviso: no veo el disco E:. El respaldo queda en la PC local.' -ForegroundColor Yellow
}

function Invoke-NativeSafe($exe, $arguments) {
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
$backupDir = Join-Path $deckRoot ("respaldo\setup51-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $backupDir | Out-Null
$backupFiles = @(
  "$dir\agent\config.json", "$dir\agent\camera-id.txt", "$dir\agent\bambu.json",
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
Write-Host 'Descargando Gerry Deck v6.1...' -ForegroundColor Cyan
foreach ($f in @('index.html','ajustes.html')) {
  Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v6\.1') { throw 'La version descargada no es v6.1.' }
$agentText = Get-Content "$dir\agent\agent.ps1" -Raw
if ($agentText -notmatch 'Gerry Deck v6\.1') { throw 'El agente descargado no es v6.1.' }
Write-Host 'Version v6.1 descargada correctamente.' -ForegroundColor Green

Write-Host 'Descargando app v5.7 para el telefono...' -ForegroundColor Cyan
curl.exe -L --fail "$rel/gerry-deck.apk" -o "$dir\gerry-deck.apk"
if (-not (Test-Path "$dir\gerry-deck.apk")) { throw 'No se descargo el APK v5.7.' }

$adb = $null
$adbCmd = Get-Command adb -ErrorAction SilentlyContinue
if ($adbCmd) { $adb = $adbCmd.Source }
if (-not $adb) {
  foreach ($candidate in @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe", "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe", 'C:\platform-tools\adb.exe')) {
    if (Test-Path $candidate) { $adb = $candidate; break }
  }
}
function Install-DeckApk {
  $install = Invoke-NativeSafe $adb @('install','-r',"$dir\gerry-deck.apk")
  if ($install.Output) { Write-Host $install.Output }
  if ($install.Output -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE|signatures do not match') {
    Write-Host 'La app anterior tiene otra firma. Reinstalando con el respaldo ya guardado...' -ForegroundColor Yellow
    $uninstall = Invoke-NativeSafe $adb @('uninstall','mx.gerrycreative.deck')
    if ($uninstall.Output) { Write-Host $uninstall.Output }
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
  Install-DeckApk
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
  Write-Host 'Aviso: no encontre adb. El panel se actualiza solo; instala el APK v5.7 si hace falta.' -ForegroundColor Yellow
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
Start-Process powershell -ArgumentList '-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"$dir\agent\agent.ps1"

$agentOk = $false
for ($i = 0; $i -lt 30; $i++) {
  try {
    $probe = Invoke-RestMethod 'http://127.0.0.1:8766/bambu/status?force=1' -TimeoutSec 20
    $agentOk = $true; break
  } catch { Start-Sleep -Milliseconds 500 }
}
if (-not $agentOk) { throw 'El agente nuevo no respondio en /bambu/status.' }
$served = Invoke-WebRequest "http://127.0.0.1:8766/?v=$v" -UseBasicParsing -TimeoutSec 10
if ($served.Content -notmatch 'Gerry Deck v6\.1') { throw 'El agente no esta sirviendo v6.1.' }
Write-Host 'Agente sirviendo v6.1 correctamente.' -ForegroundColor Green

if ($adb) {
  $reverse = Invoke-NativeSafe $adb @('reverse','tcp:8766','tcp:8766')
  if ($reverse.Code -ne 0) { Write-Host "Aviso adb reverse: $($reverse.Output)" -ForegroundColor Yellow }
  $launch = Invoke-NativeSafe $adb @('shell','monkey','-p','mx.gerrycreative.deck','-c','android.intent.category.LAUNCHER','1')
  if ($launch.Output) { Write-Host $launch.Output }
}
Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck v6.1 listo, sin Muse. Su espacio en la pantalla principal queda vacio. Errores guardados en E:\GerryDeck\memoria\errores-deck.json.' -ForegroundColor Green
