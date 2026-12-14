# Gerry Deck - instalador tipo PhoneBox
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/c78bcb73cc378eab869f78ee7c395f02b0f5a270/setup27.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/c78bcb73cc378eab869f78ee7c395f02b0f5a270'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v3.8'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
New-Item -ItemType Directory -Force "$dir\agent" | Out-Null
Remove-Item "$dir\index.html" -Force -ErrorAction SilentlyContinue
Write-Host 'Descargando Gerry Deck...' -ForegroundColor Cyan
foreach ($f in @('index.html','avatar.mp4','ajustes.html')) {
    Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
Write-Host 'Verificando version descargada...' -ForegroundColor Cyan
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v4\.0') { throw 'La version descargada no es v4.0. Revisa internet y vuelve a correr el instalador.' }
Write-Host 'Version v4.0 descargada correctamente.' -ForegroundColor Green

# Descargar APK (sin bloqueo por hash)
Write-Host 'Descargando app para el telefono...' -ForegroundColor Cyan
curl.exe -L "$rel/gerry-deck.apk" -o "$dir\gerry-deck.apk"
Write-Host 'APK descargado.' -ForegroundColor Green

# ADB oficial de Google si falta
$adb = $null
$cmd = Get-Command adb -ErrorAction SilentlyContinue
if ($cmd) { $adb = $cmd.Source }
if (-not $adb) {
    $tools = "$dir\platform-tools"
    if (-not (Test-Path "$tools\adb.exe")) {
        Write-Host 'Descargando ADB oficial de Google...' -ForegroundColor Cyan
        Invoke-WebRequest 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile "$dir\platform-tools.zip" -UseBasicParsing
        Expand-Archive "$dir\platform-tools.zip" -DestinationPath $dir -Force
    }
    $adb = "$tools\adb.exe"
}

# Arrancar agente: cerrar deck viejo y agente anterior (no toca PhoneBox en 8765)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match 'GerryCommandStation|GerryDeck|command-station' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-NetTCPConnection -LocalPort 8766 -ErrorAction SilentlyContinue | ForEach-Object {
    Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue
}
Start-Sleep 1
Start-Process powershell -ArgumentList '-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"$dir\agent\agent.ps1"
Start-Sleep 3
try { $served = Invoke-WebRequest "http://127.0.0.1:8766/?v=$v" -UseBasicParsing -TimeoutSec 5
  if ($served.Content -match 'Gerry Deck v4\.0') { Write-Host 'Agente sirviendo v4.0 correctamente.' -ForegroundColor Green }
  else { Write-Host 'OJO: el agente todavia sirve una version anterior.' -ForegroundColor Yellow }
} catch { Write-Host 'OJO: el agente no respondio todavia.' -ForegroundColor Yellow }

# Instalar en el telefono si esta conectado
Write-Host 'Buscando telefono por USB...' -ForegroundColor Cyan
Write-Host 'Si el telefono pide permitir depuracion USB, toca Permitir / Allow.' -ForegroundColor Yellow
& $adb wait-for-device
$devices = & $adb devices
Write-Host $devices
& $adb install -r "$dir\gerry-deck.apk"
& $adb shell am force-stop mx.gerrycreative.deck | Out-Null
Write-Host 'Datos de la app conservados (codigo de camara y ajustes).' -ForegroundColor Green
& $adb reverse tcp:8766 tcp:8766
& $adb shell am start -n mx.gerrycreative.deck/.MainActivity | Out-Null

Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck listo: panel en PC http://127.0.0.1:8766/ y app abierta en el telefono.' -ForegroundColor Green
Write-Host 'PhoneBox no se desinstalo ni se toco.' -ForegroundColor Green
