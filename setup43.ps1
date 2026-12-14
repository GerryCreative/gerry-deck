# Gerry Deck v5.5 - escucha maximo 8s, voz audible altavoz
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/main/setup43.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/5483adce8d92d5844849e19f44bb4f39cb3adb79'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v5.5'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

if (Test-Path 'E:\') {
  New-Item -ItemType Directory -Force 'E:\GerryDeck\memoria' | Out-Null
  New-Item -ItemType Directory -Force 'E:\GerryDeck\ollama-models' | Out-Null
  $env:OLLAMA_MODELS = 'E:\GerryDeck\ollama-models'
  [Environment]::SetEnvironmentVariable('OLLAMA_MODELS', $env:OLLAMA_MODELS, 'User')
  Write-Host 'Disco listo: E:\GerryDeck (sin borrar nada)' -ForegroundColor Green
} else {
  Write-Host 'Aviso: no veo el disco E:. Sigo en la PC y Bambu queda guardado local.' -ForegroundColor Yellow
}

New-Item -ItemType Directory -Force "$dir\agent" | Out-Null
Write-Host 'Descargando Gerry Deck v5.5...' -ForegroundColor Cyan
foreach ($f in @('index.html','avatar.mp4','ajustes.html')) {
  Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v5\.5') { throw 'La version descargada no es v5.5.' }
Write-Host 'Version v5.5 descargada correctamente.' -ForegroundColor Green

Write-Host 'Descargando app v5.5 para el telefono...' -ForegroundColor Cyan
curl.exe -L "$rel/gerry-deck.apk" -o "$dir\gerry-deck.apk"
if (-not (Test-Path "$dir\gerry-deck.apk")) { throw 'No se descargo el APK v5.5.' }

$adb = $null
$adbCmd = Get-Command adb -ErrorAction SilentlyContinue
if ($adbCmd) { $adb = $adbCmd.Source }
if (-not $adb) {
  foreach ($candidate in @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe", "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe", 'C:\platform-tools\adb.exe')) {
    if (Test-Path $candidate) { $adb = $candidate; break }
  }
}
if ($adb) {
  & $adb install -r "$dir\gerry-deck.apk"
  & $adb shell pm clear mx.gerrycreative.deck
  & $adb reverse tcp:8766 tcp:8766
} else {
  Write-Host 'Aviso: no encontre adb. El panel se actualiza solo; instala el APK v5.5 si la voz nativa aun no esta.' -ForegroundColor Yellow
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
if ($served.Content -notmatch 'Gerry Deck v5\.5') { throw 'El agente no esta sirviendo v5.5.' }
Write-Host 'Agente sirviendo v5.5 correctamente.' -ForegroundColor Green

try { $null = Invoke-RestMethod 'http://127.0.0.1:8766/ollama/status?model=qwen2.5:3b' -TimeoutSec 15; Write-Host 'Ollama revisado.' -ForegroundColor Green }
catch { Write-Host 'Aviso: Ollama no respondio todavia.' -ForegroundColor Yellow }
try { $null = Invoke-RestMethod 'http://127.0.0.1:8766/tts/status' -TimeoutSec 15; Write-Host 'Piper revisado.' -ForegroundColor Green }
catch { Write-Host 'Aviso: Piper no respondio todavia.' -ForegroundColor Yellow }
try { $null = Invoke-RestMethod 'http://127.0.0.1:8766/tts/prewarm' -Method Post -ContentType 'application/json' -Body '{}' -TimeoutSec 30; Write-Host 'Prueba TTS Piper lista.' -ForegroundColor Green }
catch { Write-Host 'Aviso: prueba TTS Piper no respondio todavia.' -ForegroundColor Yellow }

if ($adb) {
  & $adb reverse tcp:8766 tcp:8766
  & $adb shell monkey -p mx.gerrycreative.deck -c android.intent.category.LAUNCHER 1
}
Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck v5.5 listo. Escucha maximo 8 segundos aunque haya musica, 5 segundos de silencio real, y Probar voz suena tono+voz por altavoz.' -ForegroundColor Green
