# Gerry Deck v4.3 - instalador Ollama + Piper + disco externo
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/main/setup31.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/0cb62a6e6460cc4841edc04a88c328bc7a36c119'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v3.8'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
New-Item -ItemType Directory -Force "$dir\agent" | Out-Null

# Disco externo: E: por defecto, si no esta pide letra. Nunca borra nada.
$drive = 'E:'
if (-not (Test-Path "$drive\")) {
  $vol = Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.Size -gt 700GB -and $_.Size -lt 1300GB } | Select-Object -First 1
  if ($vol) { $drive = "$($vol.DriveLetter):" }
  else {
    $letter = Read-Host 'Conecta el disco externo de 1TB y escribe su letra (ejemplo E)'
    $letter = $letter.Trim().TrimEnd(':').ToUpper()
    if ($letter -notmatch '^[A-Z]$') { throw 'Letra de disco no valida.' }
    $drive = "${letter}:"
  }
}
if (-not (Test-Path "$drive\")) { throw "No se encontro el disco $drive. Conectalo y vuelve a correr el instalador." }
$root = "$drive\GerryDeck"
foreach ($sub in @('','ollama-models','piper','piper\voices','memoria','respaldo','conversaciones')) {
  New-Item -ItemType Directory -Force (Join-Path $root $sub) | Out-Null
}
Write-Host "Disco listo: $root (sin borrar nada)" -ForegroundColor Green
$env:OLLAMA_MODELS = Join-Path $root 'ollama-models'
[Environment]::SetEnvironmentVariable('OLLAMA_MODELS', $env:OLLAMA_MODELS, 'User')

Write-Host 'Descargando Gerry Deck v4.3...' -ForegroundColor Cyan
foreach ($f in @('index.html','avatar.mp4','ajustes.html')) {
  Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v4\.3') { throw 'La version descargada no es v4.3.' }
Write-Host 'Version v4.3 descargada correctamente.' -ForegroundColor Green
curl.exe -L "$rel/gerry-deck.apk" -o "$dir\gerry-deck.apk"

# Ollama oficial
$ollama = Get-Command ollama -ErrorAction SilentlyContinue
if (-not $ollama) {
  Write-Host 'Instalando Ollama oficial...' -ForegroundColor Cyan
  Invoke-WebRequest 'https://ollama.com/download/OllamaSetup.exe' -OutFile "$dir\OllamaSetup.exe" -UseBasicParsing
  Start-Process "$dir\OllamaSetup.exe" -ArgumentList '/VERYSILENT','/NORESTART' -Wait
  $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
  $ollama = Get-Command ollama -ErrorAction SilentlyContinue
}
if (-not $ollama) { throw 'Ollama no quedo instalado. Abre Ollama una vez y vuelve a correr el instalador.' }
Start-Process ollama -ArgumentList 'serve' -WindowStyle Hidden -ErrorAction SilentlyContinue
Start-Sleep 3
$models = & ollama list 2>$null | Out-String
if ($models -match 'qwen2\.5:3b') { Write-Host 'Modelo qwen2.5:3b ya esta en el disco, no se baja otra vez.' -ForegroundColor Green } else { Write-Host 'Bajando modelo qwen2.5:3b al disco externo...' -ForegroundColor Cyan; & ollama pull qwen2.5:3b; if ($LASTEXITCODE -ne 0) { throw 'No se pudo bajar qwen2.5:3b.' } }

# Piper oficial + voz espanola femenina
if (-not (Test-Path "$dir\piper\piper.exe")) {
  Write-Host 'Instalando Piper...' -ForegroundColor Cyan
  Invoke-WebRequest 'https://github.com/rhasspy/piper/releases/download/2023.11.14-2/piper_windows_amd64.zip' -OutFile "$dir\piper.zip" -UseBasicParsing
  Expand-Archive "$dir\piper.zip" -DestinationPath $dir -Force
}
$voice = 'es_ES-sharvard-medium'
foreach ($dest in @("$dir\piper\voices", "$root\piper\voices")) {
  New-Item -ItemType Directory -Force $dest | Out-Null
  if (-not (Test-Path "$dest\$voice.onnx")) {
    Invoke-WebRequest "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_ES/sharvard/medium/$voice.onnx" -OutFile "$dest\$voice.onnx" -UseBasicParsing
    Invoke-WebRequest "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_ES/sharvard/medium/$voice.onnx.json" -OutFile "$dest\$voice.onnx.json" -UseBasicParsing
  }
}
Copy-Item "$dir\piper\piper.exe" "$root\piper\piper.exe" -Force -ErrorAction SilentlyContinue
Write-Host 'Piper y voz espanola listos.' -ForegroundColor Green

# ADB oficial si falta
$adb = $null
$cmd = Get-Command adb -ErrorAction SilentlyContinue
if ($cmd) { $adb = $cmd.Source }
if (-not $adb) {
  if (-not (Test-Path "$dir\platform-tools\adb.exe")) {
    Invoke-WebRequest 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile "$dir\platform-tools.zip" -UseBasicParsing
    Expand-Archive "$dir\platform-tools.zip" -DestinationPath $dir -Force
  }
  $adb = "$dir\platform-tools\adb.exe"
}

# Reiniciar agente de verdad (no toca PhoneBox en 8765): cerrar proceso viejo del puerto y cualquier powershell corriendo agent.ps1
Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'agent\.ps1' -and $_.ProcessId -ne $PID } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique | ForEach-Object { if ($_ -ne $PID) { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue } }
for ($i=0; $i -lt 20; $i++) { if (-not (Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue)) { break }; Start-Sleep -Milliseconds 500 }
Start-Process powershell -ArgumentList '-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"$dir\agent\agent.ps1"
$agentOk=$false
for ($i=0; $i -lt 30; $i++) { try { $probe=Invoke-RestMethod 'http://127.0.0.1:8766/ollama/status?model=qwen2.5:3b' -TimeoutSec 3; $agentOk=$true; break } catch { Start-Sleep -Milliseconds 500 } }
if (-not $agentOk) { throw 'El agente nuevo no respondio en /ollama/status. Cierra el agente viejo y vuelve a correr setup31.' }
$served = Invoke-WebRequest "http://127.0.0.1:8766/?v=$v" -UseBasicParsing -TimeoutSec 10
if ($served.Content -notmatch 'Gerry Deck v4\.3') { throw 'El agente no esta sirviendo v4.3.' }
Write-Host 'Agente sirviendo v4.3 correctamente.' -ForegroundColor Green
$ollamaStatus = Invoke-RestMethod 'http://127.0.0.1:8766/ollama/status?model=qwen2.5:3b' -TimeoutSec 15
Write-Host "Ollama: instalado=$($ollamaStatus.installed) modelo listo=$($ollamaStatus.modelReady)" -ForegroundColor Green
$ttsStatus = Invoke-RestMethod 'http://127.0.0.1:8766/tts/status' -TimeoutSec 15
Write-Host "Piper: instalado=$($ttsStatus.installed) voz lista=$($ttsStatus.voiceReady) voz=$($ttsStatus.voice)" -ForegroundColor Green
try {
  $mem = Invoke-RestMethod 'http://127.0.0.1:8766/storage/save-memory' -Method Post -ContentType 'application/json' -Body '{"source":"setup31"}' -TimeoutSec 15
  Write-Host "Memoria en disco: $($mem.root)" -ForegroundColor Green
} catch { Write-Host 'Memoria: se guardara al abrir Personalizar.' -ForegroundColor Yellow }

Write-Host 'Buscando telefono por USB...' -ForegroundColor Cyan
& $adb wait-for-device
& $adb install -r "$dir\gerry-deck.apk"
& $adb shell am force-stop mx.gerrycreative.deck | Out-Null
& $adb reverse tcp:8766 tcp:8766
& $adb shell am start -n mx.gerrycreative.deck/.MainActivity | Out-Null
Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck v4.3 listo con Ollama, Piper y memoria en E:\GerryDeck.' -ForegroundColor Green
Write-Host 'PhoneBox no se desinstalo ni se toco.' -ForegroundColor Green
