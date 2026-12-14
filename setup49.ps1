# Gerry Deck v5.9 - setup49: firma APK y arranque Kokoro con reintentos
# Uso: irm https://raw.githubusercontent.com/GerryCreative/gerry-deck/main/setup49.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dir = "$env:LOCALAPPDATA\GerryDeck"
$base = 'https://raw.githubusercontent.com/GerryCreative/gerry-deck/09dfe949da5188517a283cfa93c0f3f1849177cc'
$rel = 'https://github.com/GerryCreative/gerry-deck/releases/download/v5.7'
$v = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

if (Test-Path 'E:\') {
  $deckRoot = 'E:\GerryDeck'
  New-Item -ItemType Directory -Force "$deckRoot\memoria" | Out-Null
  New-Item -ItemType Directory -Force "$deckRoot\ollama-models" | Out-Null
  $env:OLLAMA_MODELS = "$deckRoot\ollama-models"
  [Environment]::SetEnvironmentVariable('OLLAMA_MODELS', $env:OLLAMA_MODELS, 'User')
  Write-Host 'Disco listo: E:\GerryDeck (sin borrar nada)' -ForegroundColor Green
} else {
  $deckRoot = $dir
  Write-Host 'Aviso: no veo el disco E:. Kokoro queda en la PC local.' -ForegroundColor Yellow
}
$kokoroRoot = Join-Path $deckRoot 'kokoro'
foreach ($d in @($kokoroRoot, "$kokoroRoot\models", "$kokoroRoot\cache", "$kokoroRoot\logs", "$kokoroRoot\downloads", "$kokoroRoot\pip-cache")) {
  New-Item -ItemType Directory -Force $d | Out-Null
}

# Cerrar worker Kokoro anterior para poder actualizar su entorno.
Get-NetTCPConnection -LocalPort 8767 -State Listen -ErrorAction SilentlyContinue |
  Select-Object -ExpandProperty OwningProcess -Unique |
  ForEach-Object { if ($_ -ne $PID) { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue } }

function Test-PythonExe($exe) {
  if (-not $exe -or -not (Test-Path $exe)) { return $false }
  if ($exe -match 'WindowsApps') { return $false }
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $version = & $exe -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>$null
    return ($LASTEXITCODE -eq 0 -and $version -match '^3\.(10|11|12|13)$')
  } catch { return $false } finally { $ErrorActionPreference = $prevEap }
}
# Ejecuta un comando nativo sin que su stderr detenga el instalador
# (PowerShell 5.1 + ErrorActionPreference Stop convierte stderr redirigido
# en NativeCommandError). Devuelve codigo de salida y salida combinada.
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
function Find-Python {
  $candidates = @(
    "$kokoroRoot\python312\python.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python310\python.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe"
  )
  foreach ($candidate in $candidates) {
    if (Test-PythonExe $candidate) { return $candidate }
  }
  $py = Get-Command py -ErrorAction SilentlyContinue
  if ($py) {
    foreach ($tag in @('-3.12','-3.11','-3.10','-3.13')) {
      $probe = Invoke-NativeSafe $py.Source @($tag, '-c', 'import sys; print(sys.executable)')
      if ($probe.Code -eq 0) {
        $candidate = ($probe.Output -split "`n" | Select-Object -Last 1).Trim()
        if (Test-PythonExe $candidate) { return $candidate }
      }
    }
  }
  $python = Get-Command python -ErrorAction SilentlyContinue
  if ($python -and (Test-PythonExe $python.Source)) { return $python.Source }
  return $null
}

$pythonExe = Find-Python
if (-not $pythonExe) {
  Write-Host 'Instalando Python 3.12 local para Kokoro en E:\GerryDeck\kokoro\python312...' -ForegroundColor Cyan
  $pythonInstaller = "$kokoroRoot\downloads\python-3.12.10-amd64.exe"
  if (-not (Test-Path $pythonInstaller) -or (Get-Item $pythonInstaller).Length -ne 26964224) {
    curl.exe -L --fail --retry 3 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe' -o $pythonInstaller
  }
  if ((Get-Item $pythonInstaller).Length -ne 26964224) { throw 'La descarga de Python 3.12 quedo incompleta.' }
  $target = "$kokoroRoot\python312"
  $proc = Start-Process -FilePath $pythonInstaller -ArgumentList '/quiet','InstallAllUsers=0',"TargetDir=$target",'PrependPath=0','Include_pip=1','Include_test=0','Include_launcher=0','Shortcuts=0' -Wait -PassThru
  if ($proc.ExitCode -ne 0) { throw "Python 3.12 no se instalo. Codigo $($proc.ExitCode)." }
  $pythonExe = "$target\python.exe"
  if (-not (Test-PythonExe $pythonExe)) { throw 'Python 3.12 se instalo pero no responde.' }
}
Write-Host "Python para Kokoro: $pythonExe" -ForegroundColor Green

$venvPython = "$kokoroRoot\venv\Scripts\python.exe"
if ((Test-Path $venvPython) -and -not (Test-PythonExe $venvPython)) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  Move-Item "$kokoroRoot\venv" "$kokoroRoot\venv-invalido-$stamp"
  Write-Host 'Entorno Kokoro anterior incompatible apartado sin borrar.' -ForegroundColor Yellow
}
if (-not (Test-PythonExe $venvPython)) {
  Write-Host 'Creando entorno Kokoro en E:\GerryDeck\kokoro\venv...' -ForegroundColor Cyan
  $venvResult = Invoke-NativeSafe $pythonExe @('-m', 'venv', "$kokoroRoot\venv")
  if ($venvResult.Code -ne 0 -or -not (Test-Path $venvPython)) {
    throw "No se pudo crear el entorno de Kokoro. Detalle: $($venvResult.Output)"
  }
}
$env:PIP_CACHE_DIR = "$kokoroRoot\pip-cache"
$env:PIP_DISABLE_PIP_VERSION_CHECK = '1'
function Test-KokoroImport {
  $check = Invoke-NativeSafe $venvPython @('-c', 'import kokoro_onnx, soundfile')
  return $check
}
$importCheck = Test-KokoroImport
if ($importCheck.Code -ne 0) {
  $installed = $false
  $lastDetail = $importCheck.Output
  foreach ($attempt in 1..2) {
    Write-Host "Instalando Kokoro ONNX y soundfile en el entorno (intento $attempt de 2)..." -ForegroundColor Cyan
    $pipUpgrade = Invoke-NativeSafe $venvPython @('-m', 'pip', 'install', '--upgrade', 'pip')
    if ($pipUpgrade.Output) { Write-Host $pipUpgrade.Output }
    if ($pipUpgrade.Code -ne 0) { $lastDetail = $pipUpgrade.Output; continue }
    $pipInstall = Invoke-NativeSafe $venvPython @('-m', 'pip', 'install', 'kokoro-onnx==0.6.1', 'soundfile>=0.12')
    if ($pipInstall.Output) { Write-Host $pipInstall.Output }
    if ($pipInstall.Code -ne 0) { $lastDetail = $pipInstall.Output; continue }
    $importCheck = Test-KokoroImport
    if ($importCheck.Code -eq 0) { $installed = $true; break }
    $lastDetail = $importCheck.Output
  }
  if (-not $installed) {
    throw "Kokoro ONNX no se pudo instalar tras 2 intentos. Detalle: $lastDetail"
  }
}
$finalCheck = Invoke-NativeSafe $venvPython @('-c', "import kokoro_onnx, soundfile; print('Kokoro ONNX listo')")
if ($finalCheck.Output) { Write-Host $finalCheck.Output -ForegroundColor Green }
if ($finalCheck.Code -ne 0) { throw "Kokoro ONNX quedo instalado pero no importa. Detalle: $($finalCheck.Output)" }

function Download-Exact($url, $dest, $expectedSize, $label) {
  if ((Test-Path $dest) -and (Get-Item $dest).Length -eq $expectedSize) {
    Write-Host "$label ya esta descargado." -ForegroundColor Green
    return
  }
  $part = "$dest.part"
  if ((Test-Path $part) -and (Get-Item $part).Length -gt $expectedSize) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    Move-Item $part "$part-invalido-$stamp"
  }
  if ((Test-Path $part) -and (Get-Item $part).Length -eq $expectedSize) {
    Move-Item $part $dest -Force
    Write-Host "$label listo." -ForegroundColor Green
    return
  }
  Write-Host "Descargando $label..." -ForegroundColor Cyan
  curl.exe -L --fail --retry 3 -C - $url -o $part
  if ($LASTEXITCODE -ne 0) { throw "No se descargo $label." }
  if ((Get-Item $part).Length -ne $expectedSize) {
    throw "$label quedo incompleto: $((Get-Item $part).Length) de $expectedSize bytes."
  }
  Move-Item $part $dest -Force
  Write-Host "$label listo." -ForegroundColor Green
}
Download-Exact 'https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/kokoro-v1.0.onnx' "$kokoroRoot\models\kokoro-v1.0.onnx" 325505369 'modelo Kokoro v1.0'
Download-Exact 'https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/voices-v1.0.bin' "$kokoroRoot\models\voices-v1.0.bin" 28214398 'voces Kokoro v1.0'

New-Item -ItemType Directory -Force "$dir\agent" | Out-Null
Write-Host 'Descargando Gerry Deck v5.9...' -ForegroundColor Cyan
foreach ($f in @('index.html','avatar.mp4','ajustes.html')) {
  Invoke-WebRequest "$base/$f`?v=$v" -OutFile "$dir\$f" -UseBasicParsing
}
Invoke-WebRequest "$base/agent/agent.ps1`?v=$v" -OutFile "$dir\agent\agent.ps1" -UseBasicParsing
Invoke-WebRequest "$base/agent/kokoro_tts.py`?v=$v" -OutFile "$dir\agent\kokoro_tts.py" -UseBasicParsing
Copy-Item "$dir\agent\kokoro_tts.py" "$kokoroRoot\kokoro_tts.py" -Force
$html = Get-Content "$dir\index.html" -Raw
if ($html -notmatch 'Gerry Deck v5\.9') { throw 'La version descargada no es v5.9.' }
if ($html -notmatch 'Kokoro en la PC') { throw 'El panel descargado no trae Kokoro.' }
Write-Host 'Version v5.9 descargada correctamente.' -ForegroundColor Green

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
# Respaldo previo: configuracion, camara y Bambu quedan en PC/disco antes
# de cualquier reinstalacion por firma incompatible.
$backupDir = Join-Path $deckRoot ("respaldo\\setup49-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $backupDir | Out-Null
$backupFiles = @(
  "$dir\agent\config.json", "$dir\agent\camera-id.txt", "$dir\agent\bambu.json", "$dir\agent\inbox.json",
  "$deckRoot\memoria\bambu.json", "$deckRoot\memoria\errores-deck.json"
)
foreach ($bf in $backupFiles) {
  if (Test-Path $bf) {
    $destName = ($bf -replace '[:\\]','_')
    Copy-Item $bf (Join-Path $backupDir $destName) -Force
  }
}
Write-Host "Respaldo de configuracion y camara: $backupDir" -ForegroundColor Green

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
  # Restaurar respaldo en la PC (la app nueva lee config/camara desde el agente).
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
  Write-Host 'Aviso: no encontre adb. El panel se actualiza solo; instala el APK v5.7 si la voz nativa aun no esta.' -ForegroundColor Yellow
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
if ($served.Content -notmatch 'Gerry Deck v5\.9') { throw 'El agente no esta sirviendo v5.9.' }
Write-Host 'Agente sirviendo v5.9 correctamente.' -ForegroundColor Green

try { $null = Invoke-RestMethod 'http://127.0.0.1:8766/ollama/status?model=qwen2.5:3b' -TimeoutSec 15; Write-Host 'Ollama revisado.' -ForegroundColor Green }
catch { Write-Host 'Aviso: Ollama no respondio todavia.' -ForegroundColor Yellow }

Write-Host 'Arrancando Kokoro ef_dora y generando una frase real...' -ForegroundColor Cyan
# /tts/status arranca el worker en segundo plano y responde de inmediato;
# hay que esperar/reintentar hasta que el modelo cargue, no fallar a la primera.
$ttsStatus = $null
for ($attempt = 1; $attempt -le 3; $attempt++) {
  for ($i = 0; $i -lt 45; $i++) {
    try { $ttsStatus = Invoke-RestMethod 'http://127.0.0.1:8766/tts/status' -TimeoutSec 10 } catch { $ttsStatus = $null }
    if ($ttsStatus -and $ttsStatus.ok -and $ttsStatus.voice -eq 'ef_dora') { break }
    Start-Sleep -Seconds 2
  }
  if ($ttsStatus -and $ttsStatus.ok -and $ttsStatus.voice -eq 'ef_dora') { break }
  Write-Host "Kokoro aun no responde (intento $attempt de 3). Revisando worker..." -ForegroundColor Yellow
  # Cerrar solo un worker trabado en 8767 y dejar que el agente lo relance.
  Get-NetTCPConnection -LocalPort 8767 -State Listen -ErrorAction SilentlyContinue |
    Select-Object -ExpandProperty OwningProcess -Unique |
    ForEach-Object { if ($_ -ne $PID) { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue } }
  Start-Sleep -Seconds 2
}
if (-not $ttsStatus -or -not $ttsStatus.ok -or $ttsStatus.voice -ne 'ef_dora') {
  $logTail = ''
  foreach ($logFile in @("$kokoroRoot\logs\kokoro-worker.err.log", "$kokoroRoot\logs\kokoro-worker.log")) {
    if (Test-Path $logFile) {
      $tail = (Get-Content $logFile -Tail 15 -ErrorAction SilentlyContinue) -join "`n"
      if ($tail) { $logTail += "`n--- $logFile ---`n$tail" }
    }
  }
  $errDetail = if ($ttsStatus) { "$($ttsStatus.error) $($ttsStatus.detail)" } else { 'sin respuesta del agente' }
  try {
    $errPayload = @{type='kokoro-worker';detail="setup49: $errDetail";solution='Revisar logs en E:\GerryDeck\kokoro\logs y reintentar setup49';version='5.9'} | ConvertTo-Json -Compress
    $null = Invoke-RestMethod 'http://127.0.0.1:8766/deck-error' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($errPayload)) -TimeoutSec 10
  } catch {}
  throw "Kokoro no quedo listo tras 3 intentos: $errDetail$logTail"
}
Write-Host 'Kokoro ef_dora listo.' -ForegroundColor Green
$phrase = 'Hola, Gerry. Soy Muse. Así te voy a hablar, con calma y clarito.'
$payload = @{text=$phrase;rate=0.96;voice='ef_dora';lang='es'} | ConvertTo-Json -Compress
$tts = Invoke-RestMethod 'http://127.0.0.1:8766/tts' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec 120
if (-not $tts.ok -or $tts.voice -ne 'ef_dora' -or -not $tts.audio -or $tts.audio.Length -lt 10000) {
  throw "Kokoro no genero la frase real: $($tts.error) $($tts.detail)"
}
$testWav = "$kokoroRoot\cache\prueba-kokoro-ef-dora.wav"
[IO.File]::WriteAllBytes($testWav, [Convert]::FromBase64String($tts.audio))
Write-Host "Frase real Kokoro ef_dora generada: $testWav" -ForegroundColor Green

$prewarm = Invoke-RestMethod 'http://127.0.0.1:8766/tts/prewarm' -Method Post -ContentType 'application/json' -Body '{}' -TimeoutSec 180
if (-not $prewarm.ok) { throw 'Kokoro genero la frase, pero no completo el precalentado.' }
Start-Sleep -Seconds 5
Write-Host 'Kokoro precalentado y frases comunes en cache.' -ForegroundColor Green

if ($adb) {
  $reverse = Invoke-NativeSafe $adb @('reverse','tcp:8766','tcp:8766')
  if ($reverse.Code -ne 0) { Write-Host "Aviso adb reverse: $($reverse.Output)" -ForegroundColor Yellow }
  $launch = Invoke-NativeSafe $adb @('shell','monkey','-p','mx.gerrycreative.deck','-c','android.intent.category.LAUNCHER','1')
  if ($launch.Output) { Write-Host $launch.Output }
}
Start-Process "http://127.0.0.1:8766/?v=$v"
Write-Host 'Gerry Deck v5.9 listo. Voz simple: toca, di una frase, responde y termina. Errores guardados en E:\GerryDeck\memoria\errores-deck.json.' -ForegroundColor Green
