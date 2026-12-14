param([switch]$Worker)
# Gerry Deck Agent v6.0 concurrente — solo 127.0.0.1, whitelist, sin puertos publicos
$script:DeckAgentPath=$MyInvocation.MyCommand.Path
$ErrorActionPreference='SilentlyContinue'
$root=Split-Path -Parent $MyInvocation.MyCommand.Path
$panel=Join-Path (Split-Path -Parent $root) 'index.html'
$configPath=Join-Path $root 'config.json'
$inboxPath=Join-Path $root 'inbox.json'
$cameraIdPath=Join-Path $root 'camera-id.txt'
$photoFolder=Join-Path $env:USERPROFILE 'Documents\phone box'
if(Test-Path $configPath){try{$c=Get-Content $configPath -Raw|ConvertFrom-Json;if($c.photoFolder){$photoFolder=$c.photoFolder}}catch{}}

# Core Audio determinista: mute/unmute y volumen por endpoint, sin toggle a ciegas
if(-not ([System.Management.Automation.PSTypeName]'GerryAudio').Type){
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorComObject {}
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int EnumAudioEndpoints(int dataFlow,int stateMask,out IntPtr devices); int GetDefaultAudioEndpoint(int dataFlow,int role,out IMMDevice device); }
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { int Activate(ref Guid iid,int clsCtx,IntPtr activationParams,[MarshalAs(UnmanagedType.IUnknown)] out object iface); }
[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {
 int RegisterControlChangeNotify(IntPtr pNotify); int UnregisterControlChangeNotify(IntPtr pNotify);
 int GetChannelCount(out uint count); int SetMasterVolumeLevel(float level,ref Guid ctx);
 int SetMasterVolumeLevelScalar(float level,ref Guid ctx); int GetMasterVolumeLevel(out float level);
 int GetMasterVolumeLevelScalar(out float level); int SetChannelVolumeLevel(uint ch,float level,ref Guid ctx);
 int SetChannelVolumeLevelScalar(uint ch,float level,ref Guid ctx); int GetChannelVolumeLevel(uint ch,out float level);
 int GetChannelVolumeLevelScalar(uint ch,out float level); int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute,ref Guid ctx);
 int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute); int GetVolumeStepInfo(out uint step,out uint count);
 int VolumeStepUp(ref Guid ctx); int VolumeStepDown(ref Guid ctx); int QueryHardwareSupport(out uint mask);
 int GetVolumeRange(out float min,out float max,out float inc);
}
public static class GerryAudio {
 static IAudioEndpointVolume Endpoint(){
  var en=(IMMDeviceEnumerator)new MMDeviceEnumeratorComObject(); IMMDevice dev;
  int hr=en.GetDefaultAudioEndpoint(0,1,out dev); if(hr!=0) throw new COMException("GetDefaultAudioEndpoint",hr);
  Guid iid=new Guid("5CDF2C82-841E-4546-9722-0CF74078229A"); object o;
  hr=dev.Activate(ref iid,23,IntPtr.Zero,out o); if(hr!=0) throw new COMException("Activate",hr);
  return (IAudioEndpointVolume)o;
 }
 public static bool GetMute(){ bool m; Guid g=Guid.Empty; int hr=Endpoint().GetMute(out m); if(hr!=0)throw new COMException("GetMute",hr); return m; }
 public static bool SetMute(bool mute){ Guid g=Guid.Empty; int hr=Endpoint().SetMute(mute,ref g); if(hr!=0)throw new COMException("SetMute",hr); return GetMute(); }
 public static int SetVolume(int level){ Guid g=Guid.Empty; float scalar=Math.Max(0,Math.Min(100,level))/100f;
  int hr=Endpoint().SetMasterVolumeLevelScalar(scalar,ref g); if(hr!=0)throw new COMException("SetVolume",hr);
  float now; hr=Endpoint().GetMasterVolumeLevelScalar(out now); if(hr!=0)throw new COMException("GetVolume",hr);
  return (int)Math.Round(now*100); }
}
"@
}
function Set-PCMute($mute){
 try{return @{ok=$true;muted=[GerryAudio]::SetMute([bool]$mute);how='core-audio'}}catch{
  # Fallback con estado solo si Core Audio no responde: una tecla mute y reporte honesto
  $w=New-Object -ComObject WScript.Shell;$w.SendKeys([char]173)
  return @{ok=$false;muted=$null;how='fallback-key';error=$_.Exception.Message}}
}
function Set-PCVolume($level,$unmute){
 try{$now=[GerryAudio]::SetVolume([int]$level);$muted=[GerryAudio]::GetMute()
  if($unmute -and $muted){$muted=[GerryAudio]::SetMute($false)}
  return @{ok=$true;level=$now;muted=$muted;how='core-audio'}}catch{
  $w=New-Object -ComObject WScript.Shell
  1..50|ForEach-Object{$w.SendKeys([char]174)};1..[math]::Round($level/2)|ForEach-Object{$w.SendKeys([char]175)}
  return @{ok=$false;level=$level;muted=$null;how='fallback-keys';error=$_.Exception.Message}}
}
function Get-SpotifyExe(){
 $exe=Join-Path $env:APPDATA 'Spotify\Spotify.exe'
 if(Test-Path $exe){return $exe}
 $cmd=Get-Command Spotify.exe -ErrorAction SilentlyContinue
 if($cmd){return $cmd.Source}
 return $null
}
function Recover-Spotify{
 $procs=@(Get-Process Spotify -ErrorAction SilentlyContinue)
 $hung=@($procs|Where-Object{try{-not $_.Responding}catch{$true}})
 $recovered=$false
 if($hung.Count -gt 0){
  # Proceso colgado: cerrar todo Spotify para quitar el dialogo force-close y reabrir limpio
  $procs|Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 1200;$recovered=$true;$procs=@()
 }
 if($procs.Count -eq 0){
  $exe=Get-SpotifyExe
  if($exe){Start-Process $exe}else{Start-Process 'spotify:'}
  $recovered=$true
  for($i=0;$i -lt 16;$i++){Start-Sleep -Milliseconds 500
   $p=@(Get-Process Spotify -ErrorAction SilentlyContinue|Where-Object{try{$_.Responding}catch{$false}})
   if($p.Count -gt 0){break}}
 }
 $alive=@(Get-Process Spotify -ErrorAction SilentlyContinue|Where-Object{try{$_.Responding}catch{$false}})
 return @{ok=($alive.Count -gt 0);recovered=$recovered;processes=$alive.Count}
}


function Send-MediaKey($vk){
 if(-not ([System.Management.Automation.PSTypeName]'Win32.MediaKey').Type){
  Add-Type '[DllImport("user32.dll")]public static extern void keybd_event(byte bVk,byte bScan,uint dwFlags,UIntPtr dwExtraInfo);' -Name MediaKey -Namespace Win32}
 [Win32.MediaKey]::keybd_event($vk,0,0,[UIntPtr]::Zero);Start-Sleep -Milliseconds 60;[Win32.MediaKey]::keybd_event($vk,0,2,[UIntPtr]::Zero)
}
function Get-PlaybackState{
 $state=@{playing=$false;title='';artist='';status='';source='';known=$false}
 try{
  Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
  function Await-WinRT2($op,$type){
   $asTask=[System.WindowsRuntimeSystemExtensions].GetMethods()|Where-Object{$_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1}|Select-Object -First 1
   $task=$asTask.MakeGenericMethod($type).Invoke($null,@($op));$task.Wait();return $task.Result}
  $mgrType=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]
  $mgr=Await-WinRT2 ($mgrType::RequestAsync()) $mgrType
  $best=$null;$bestScore=-1;$bestProps=$null;$bestInfo=$null
  foreach($cand in @($mgr.GetSessions())){
   try{$props=Await-WinRT2 ($cand.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,Windows.Media.Control,ContentType=WindowsRuntime])
    $info=$cand.GetPlaybackInfo();$score=0
    if($cand.SourceAppUserModelId -match 'spotify'){$score+=100}
    if([int]$info.PlaybackStatus -eq 4){$score+=50}
    if($props.Title){$score+=20}
    if($score -gt $bestScore){$bestScore=$score;$best=$cand;$bestProps=$props;$bestInfo=$info}}catch{}}
  if($best -and $bestProps.Title){
   $st=[int]$bestInfo.PlaybackStatus
   return @{playing=($st -eq 4);title=[string]$bestProps.Title;artist=[string]$bestProps.Artist;status=$st;source=[string]$best.SourceAppUserModelId;known=$true}}
 }catch{}
 try{$win=Get-Process Spotify -ErrorAction SilentlyContinue|Where-Object{$_.MainWindowTitle -and $_.MainWindowTitle -notmatch '^Spotify( Premium| Free)?$'}|Select-Object -First 1
  if($win){return @{playing=$true;title=$win.MainWindowTitle;artist='';status=4;source='SpotifyWindowTitle';known=$true}}}catch{}
 return $state
}
function Ensure-SpotifyState($wantPlaying){
 $recovered=$false
 $st=Get-PlaybackState
 if($st.known -and $st.playing -eq $wantPlaying){return @{ok=$true;confirmed=$true;playing=$st.playing;recovered=$false;title=$st.title}}
 # Si se pide play y no hay sesion, recuperar/abrir primero
 if($wantPlaying -and -not $st.known){$r=Recover-Spotify;$recovered=$r.recovered;Start-Sleep -Milliseconds 700}
 for($try=0;$try -lt 2;$try++){
  Send-MediaKey 0xB3
  Start-Sleep -Milliseconds 1000
  $st=Get-PlaybackState
  if($st.known -and $st.playing -eq $wantPlaying){return @{ok=$true;confirmed=$true;playing=$st.playing;recovered=$recovered;title=$st.title}}
  if(-not $st.known -and -not $wantPlaying){return @{ok=$true;confirmed=$true;playing=$false;recovered=$recovered;title=''}}
 }
 # No se confirmo: recuperar Spotify colgado y reintentar una vez
 $r=Recover-Spotify;$recovered=$true
 if(-not $r.ok){return @{ok=$false;confirmed=$false;playing=$st.playing;recovered=$recovered;error='spotify_no_responde'}}
 Start-Sleep -Milliseconds 800
 $st=Get-PlaybackState
 if($st.known -and $st.playing -eq $wantPlaying){return @{ok=$true;confirmed=$true;playing=$st.playing;recovered=$recovered;title=$st.title}}
 if(-not $wantPlaying -and -not $st.known){return @{ok=$true;confirmed=$true;playing=$false;recovered=$recovered;title=''}}
 Send-MediaKey 0xB3;Start-Sleep -Milliseconds 1000;$st=Get-PlaybackState
 if($st.known -and $st.playing -eq $wantPlaying){return @{ok=$true;confirmed=$true;playing=$st.playing;recovered=$recovered;title=$st.title}}
 return @{ok=$false;confirmed=$false;playing=$st.playing;recovered=$recovered;error='estado_no_confirmado';title=$st.title}
}

# Ollama conversacional local v4.3: solo 127.0.0.1, sin nube
function Get-OllamaRamGB{
 try{return [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,1)}catch{return 0}
}
function Get-OllamaStatus($model){
 if($model -notin @('qwen2.5:3b','llama3.2:3b')){$model='qwen2.5:3b'}
 $ram=Get-OllamaRamGB
 $recommended=if($ram -ge 8){'qwen2.5:3b'}else{'llama3.2:3b'}
 try{
  $tags=Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/tags' -Method Get -TimeoutSec 2
  $models=@($tags.models | ForEach-Object {$_.name})
  $ready=@($models | Where-Object {$_ -eq $model -or $_ -like "$model*"}).Count -gt 0
  return @{ok=$true;installed=$true;model=$model;modelReady=$ready;models=$models;recommended=$recommended;ramGB=$ram;error=''}
 }catch{
  return @{ok=$false;installed=$false;model=$model;modelReady=$false;models=@();recommended=$recommended;ramGB=$ram;error='ollama_no_instalado_o_no_responde'}
 }
}
function Invoke-OllamaChat($obj){
 $model=[string]$obj.model
 if($model -notin @('qwen2.5:3b','llama3.2:3b')){$model='qwen2.5:3b'}
 $status=Get-OllamaStatus $model
 if(-not $status.installed){return @{ok=$false;installed=$false;model=$model;error='ollama_no_instalado';guide='Instala Ollama y baja el modelo solo con aprobacion de Gerry.'}}
 if(-not $status.modelReady){return @{ok=$false;installed=$true;model=$model;error='modelo_no_descargado';guide='Falta bajar el modelo con aprobacion de Gerry.'}}
 $messages=@()
 $context=[string]$obj.context
 if($context){$messages+=@{role='system';content=$context}}
 foreach($m in @($obj.messages | Select-Object -Last 4)){
  $role=[string]$m.role;if($role -notin @('user','assistant','system')){$role='user'}
  $content=[string]$m.content;if($content.Length -gt 1200){$content=$content.Substring(0,1200)}
  if($content){$messages+=@{role=$role;content=$content}}
 }
 if($messages.Count -eq 0){return @{ok=$false;model=$model;error='sin_mensaje'}}
 $payload=@{model=$model;messages=$messages;stream=$false;keep_alive='30m';options=@{temperature=0.6;num_predict=80}} | ConvertTo-Json -Depth 8
 try{
  $r=Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/chat' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec 8
  $reply=[string]$r.message.content
  if(-not $reply){return @{ok=$false;model=$model;error='respuesta_vacia'}}
  return @{ok=$true;installed=$true;model=$model;reply=$reply.Trim();error=''}
 }catch{
  return @{ok=$false;installed=$true;model=$model;error='ollama_timeout_o_error';detail=$_.Exception.Message}
 }
}

function Invoke-OllamaWarm($obj){
 $model=[string]$obj.model
 if($model -notin @('qwen2.5:3b','llama3.2:3b')){$model='qwen2.5:3b'}
 $status=Get-OllamaStatus $model
 if(-not $status.installed -or -not $status.modelReady){return @{ok=$false;model=$model;error='ollama_no_listo'}}
 $payload=@{model=$model;messages=@(@{role='user';content='hola'});stream=$false;keep_alive='30m';options=@{num_predict=1}} | ConvertTo-Json -Depth 8
 try{$null=Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/chat' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec 30;return @{ok=$true;model=$model;warm=$true}}catch{return @{ok=$false;model=$model;error='ollama_warm_error'}}
}

# Kokoro TTS local v5.7: ef_dora en espanol, worker persistente y fallback Android
function Get-KokoroRoot{
 if(Test-Path 'E:\'){return 'E:\GerryDeck\kokoro'}
 return (Join-Path $env:LOCALAPPDATA 'GerryDeck\kokoro')
}
function Get-KokoroPaths{
 $root=Get-KokoroRoot
 return @{
  root=$root
  python=(Join-Path $root 'venv\Scripts\python.exe')
  pythonw=(Join-Path $root 'venv\Scripts\pythonw.exe')
  script=(Join-Path $root 'kokoro_tts.py')
  model=(Join-Path $root 'models\kokoro-v1.0.onnx')
  voices=(Join-Path $root 'models\voices-v1.0.bin')
  cache=(Join-Path $root 'cache')
  log=(Join-Path $root 'logs\kokoro-worker.log')
  err=(Join-Path $root 'logs\kokoro-worker.err.log')
 }
}
function Get-KokoroWorkerStatus{
 try{return Invoke-RestMethod -Uri 'http://127.0.0.1:8767/status' -Method Get -TimeoutSec 1}catch{return $null}
}
function Get-KokoroStatus{
 $paths=Get-KokoroPaths
 $installed=(Test-Path $paths.python) -and (Test-Path $paths.script)
 $voiceReady=(Test-Path $paths.model) -and (Test-Path $paths.voices)
 $worker=Get-KokoroWorkerStatus
 if($worker -and $worker.ok){return $worker}
 $error=if(-not $installed){'kokoro_no_instalado_en_E'}elseif(-not $voiceReady){'modelo_kokoro_no_descargado_en_E'}else{'kokoro_worker_no_responde'}
 return @{ok=$false;installed=[bool]$installed;voiceReady=[bool]$voiceReady;engine='kokoro';voice='ef_dora';lang='es';root=$paths.root;python=$paths.python;script=$paths.script;modelPath=$paths.model;voicesPath=$paths.voices;cachePath=$paths.cache;error=$error}
}
function Ensure-KokoroWorker{
 $worker=Get-KokoroWorkerStatus
 if($worker -and $worker.ok){return $worker}
 $paths=Get-KokoroPaths
 if(-not ((Test-Path $paths.python) -and (Test-Path $paths.script) -and (Test-Path $paths.model) -and (Test-Path $paths.voices))){
  return Get-KokoroStatus
 }
 foreach($d in @($paths.root,(Join-Path $paths.root 'models'),$paths.cache,(Join-Path $paths.root 'logs'))){New-Item -ItemType Directory -Force $d | Out-Null}
 # Si quedo un worker viejo trabado en 8767, cerrarlo antes de arrancar el nuevo.
 Get-NetTCPConnection -LocalPort 8767 -State Listen -ErrorAction SilentlyContinue |
  Select-Object -ExpandProperty OwningProcess -Unique |
  ForEach-Object {if($_ -ne $PID){Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue}}
 $exe=if(Test-Path $paths.pythonw){$paths.pythonw}else{$paths.python}
 $args=@('-u',('"'+$paths.script+'"'),'--root',('"'+$paths.root+'"'),'--model',('"'+$paths.model+'"'),'--voices',('"'+$paths.voices+'"'),'--cache',('"'+$paths.cache+'"'),'--port','8767')
 Start-Process -FilePath $exe -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $paths.log -RedirectStandardError $paths.err | Out-Null
 for($i=0;$i -lt 24;$i++){
  Start-Sleep -Milliseconds 500
  $worker=Get-KokoroWorkerStatus
  if($worker -and $worker.ok){return $worker}
 }
 $status=Get-KokoroStatus
 $tail=''
 if(Test-Path $paths.err){try{$tail=((Get-Content $paths.err -Tail 8 -ErrorAction SilentlyContinue) -join ' | ')}catch{}}
 if($tail){$status.detail=$tail}
 return $status
}
function Invoke-KokoroTts($obj){
 $sw=[Diagnostics.Stopwatch]::StartNew()
 $status=Ensure-KokoroWorker
 if(-not $status.ok){
  return @{ok=$false;installed=$status.installed;voiceReady=$status.voiceReady;engine='kokoro';voice='ef_dora';root=$status.root;modelPath=$status.modelPath;voicesPath=$status.voicesPath;error=$status.error;detail=[string]$status.detail;ms=$sw.ElapsedMilliseconds}
 }
 $text=[string]$obj.text;if($text.Length -gt 600){$text=$text.Substring(0,600)}
 if(-not $text.Trim()){return @{ok=$false;engine='kokoro';voice='ef_dora';error='sin_texto';ms=0}}
 $rate=0.96;try{$rate=[double]$obj.rate}catch{}
 if($rate -lt 0.8){$rate=0.8};if($rate -gt 1.1){$rate=1.1}
 try{
  $payload=@{text=$text;rate=$rate}|ConvertTo-Json -Compress
  $r=Invoke-RestMethod -Uri 'http://127.0.0.1:8767/tts' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec 12
  if(-not $r.ms){$r|Add-Member -NotePropertyName ms -NotePropertyValue $sw.ElapsedMilliseconds -Force}
  return $r
 }catch{
  return @{ok=$false;engine='kokoro';voice='ef_dora';error='kokoro_worker_error';detail=$_.Exception.Message;ms=$sw.ElapsedMilliseconds}
 }
}
function Start-KokoroPrewarm{
 # v5.9: prewarm en segundo plano, nunca bloquea al agente ni a la UI
 $status=Get-KokoroStatus
 try{
  $ps=[powershell]::Create()
  [void]$ps.AddScript({param($agentPath). $agentPath -Worker;$s=Ensure-KokoroWorker;if($s.ok){try{Invoke-RestMethod -Uri 'http://127.0.0.1:8767/prewarm' -Method Post -ContentType 'application/json' -Body '{}' -TimeoutSec 120|Out-Null}catch{}}}).AddArgument($script:DeckAgentPath)
  [void]$ps.BeginInvoke()
 }catch{}
 return @{ok=$true;engine='kokoro';voice='ef_dora';prewarming=$true;phrases=@();status=$status}
}
function Start-KokoroWorkerAsync{
 try{
  $ps=[powershell]::Create()
  [void]$ps.AddScript({param($agentPath). $agentPath -Worker;[void](Ensure-KokoroWorker)}).AddArgument($script:DeckAgentPath)
  [void]$ps.BeginInvoke()
 }catch{}
}


# Disco externo# Disco externo 1TB v4.3: GerryDeck sin borrar disco, fallback PC
function Get-DeckStorage{
 $localRoot=Join-Path $env:LOCALAPPDATA 'GerryDeck'
 $chosen=''
 if(Test-Path 'E:\'){$chosen='E:\GerryDeck'}
 if(-not $chosen -and $env:GERRYDECK_STORAGE -and (Test-Path $env:GERRYDECK_STORAGE)){$chosen=$env:GERRYDECK_STORAGE}
 if(-not $chosen){
  $cfgPath=Join-Path $localRoot 'storage.json'
  if(Test-Path $cfgPath){try{$cfg=Get-Content $cfgPath -Raw|ConvertFrom-Json;if($cfg.root -and (Test-Path $cfg.root)){$chosen=[string]$cfg.root}}catch{}}
 }
 $detected=@()
 try{
  $detected=@(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=2" | ForEach-Object {
   @{drive=$_.DeviceID;label=[string]$_.VolumeName;sizeGB=[math]::Round($_.Size/1GB,0);freeGB=[math]::Round($_.FreeSpace/1GB,0)}
  })
 }catch{}
 if(-not $chosen){
  $disk=$detected | Where-Object {$_.sizeGB -ge 700 -and $_.sizeGB -le 1300} | Select-Object -First 1
  if($disk){$chosen=Join-Path ($disk.drive+'\') 'GerryDeck'}
 }
 $connected=[bool]$chosen
 $root=if($connected){$chosen}else{Join-Path $localRoot 'memoria-local'}
 foreach($sub in @('','ollama-models','kokoro','kokoro\models','kokoro\cache','kokoro\logs','memoria','respaldo','conversaciones')){
  $dir=if($sub){Join-Path $root $sub}else{$root}
  New-Item -ItemType Directory -Force $dir | Out-Null
 }
 $env:OLLAMA_MODELS=Join-Path $root 'ollama-models'
 return @{ok=$true;connected=$connected;root=$root;fallback=(-not $connected);detected=$detected;ollamaModels=$env:OLLAMA_MODELS;
  aviso=$(if($connected){'Disco externo conectado: memoria y modelos en '+$root}else{'Disco externo no conectado: uso respaldo en la PC y aviso en el deck.'})}
}
function Save-DeckMemory($obj){
 $st=Get-DeckStorage;$mem=Join-Path $st.root 'memoria';$backup=Join-Path $st.root 'respaldo'
 $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
 $files=@{
  'memoria.md'=[string]$obj.memoria;
  'personalidad.md'=[string]$obj.personalidad;
  'alma.md'=[string]$obj.alma;
  'rutinas.json'=($obj.rutinas|ConvertTo-Json -Depth 8);
  'comandos.json'=($obj.comandos|ConvertTo-Json -Depth 8);
  'conversaciones-resumen.json'=($obj.conversaciones|ConvertTo-Json -Depth 8)
 }
 foreach($name in $files.Keys){
  $path=Join-Path $mem $name
  if(Test-Path $path){Copy-Item $path (Join-Path $backup ($stamp+'-'+$name)) -Force}
  $files[$name] | Out-File $path -Encoding utf8
 }
 return @{ok=$true;connected=$st.connected;fallback=$st.fallback;root=$st.root;aviso=$st.aviso;savedAt=(Get-Date).ToString('o')}
}



function Save-DeckError($obj){
 $st=Get-DeckStorage;$mem=Join-Path $st.root 'memoria';New-Item -ItemType Directory -Force $mem|Out-Null
 $path=Join-Path $mem 'errores-deck.json';$rows=@()
 if(Test-Path $path){try{$rows=@(Get-Content $path -Raw|ConvertFrom-Json)}catch{$rows=@()}}
 $type=[string]$obj.type;$detail=[string]$obj.detail;$key=$type+'|'+$detail.Substring(0,[Math]::Min(80,$detail.Length))
 $now=(Get-Date).ToString('o');$found=$null
 foreach($r in $rows){if($r.key -eq $key){$found=$r;break}}
 if($found){$found.count=[int]$found.count+1;$found|Add-Member -NotePropertyName lastAt -NotePropertyValue $now -Force;if($obj.solution){$found|Add-Member -NotePropertyName solution -NotePropertyValue ([string]$obj.solution) -Force}}
 else{$rows+=@([pscustomobject]@{key=$key;type=$type;detail=$detail;solution=[string]$obj.solution;version=[string]$obj.version;count=1;firstAt=$now;lastAt=$now})}
 @($rows|Select-Object -Last 200)|ConvertTo-Json -Depth 6|Out-File $path -Encoding utf8
 return @{ok=$true;stored=$path;count=@($rows).Count}
}

# Bambu Lab LAN MQTT v4.5: TLS 8883, usuario bblp, codigo solo local PC/disco
$script:bambuCache=$null;$script:bambuCacheAt=[datetime]::MinValue
function Get-BambuConfigPath{
 $candidates=@()
 if($env:GERRYDECK_STORAGE){$candidates+=Join-Path $env:GERRYDECK_STORAGE 'memoria\bambu.json'}
 $candidates+='E:\GerryDeck\memoria\bambu.json'
 $candidates+=Join-Path $root 'bambu.json'
 foreach($c in $candidates){if(Test-Path $c){return $c}}
 if(Test-Path 'E:\GerryDeck\memoria'){return 'E:\GerryDeck\memoria\bambu.json'}
 return Join-Path $root 'bambu.json'
}
function Read-BambuConfig{
 $path=Get-BambuConfigPath
 if(Test-Path $path){try{$obj=Get-Content $path -Raw|ConvertFrom-Json;return @($obj.printers)}catch{}}
 return @()
}
function Save-BambuConfig($obj){
 $old=@(Read-BambuConfig);$clean=@()
 foreach($p in @($obj.printers | Select-Object -First 4)){
  $name=([string]$p.name).Trim();$ip=([string]$p.ip).Trim();$serial=([string]$p.serial).Trim().ToUpper();$code=([string]$p.accessCode).Trim()
  if(-not $name -and -not $ip -and -not $serial){continue}
  if($ip -notmatch '^[A-Za-z0-9.-]+$'){return @{ok=$false;error='IP o nombre local invalido: '+$ip}}
  if($serial -and $serial -notmatch '^[A-Z0-9]+$'){return @{ok=$false;error='Serie invalida'}}
  if(-not $code){
   $prev=$old | Where-Object {($serial -and $_.serial -eq $serial) -or ($ip -and $_.ip -eq $ip)} | Select-Object -First 1
   if($prev){$code=[string]$prev.accessCode}
  }
  if(-not $name){$name='Bambu Lab'}
  $clean+=@{name=$name;ip=$ip;serial=$serial;accessCode=$code}
 }
 $path=Get-BambuConfigPath;$dir=Split-Path -Parent $path;New-Item -ItemType Directory -Force $dir|Out-Null
 @{printers=$clean;updatedAt=(Get-Date).ToString('o')}|ConvertTo-Json -Depth 5|Out-File $path -Encoding utf8
 $script:bambuCache=$null
 $savedAt=(Get-Date).ToString('o');return @{ok=$true;version='6.0';updatedAt=$savedAt;count=$clean.Count;printers=@($clean|ForEach-Object{@{name=$_.name;ip=$_.ip;serial=$_.serial;accessCodeSet=[bool]$_.accessCode}});stored=$path}
}
function Get-BambuPublicConfig{
 $path=Get-BambuConfigPath;$updatedAt='';if(Test-Path $path){try{$updatedAt=[string](Get-Content $path -Raw|ConvertFrom-Json).updatedAt}catch{}};return @{ok=$true;version='6.0';updatedAt=$updatedAt;stored=$path;printers=@(Read-BambuConfig|ForEach-Object{@{name=[string]$_.name;ip=[string]$_.ip;serial=[string]$_.serial;accessCodeSet=[bool]$_.accessCode}})}
}
function ConvertTo-MqttBytes($text){return [Text.Encoding]::UTF8.GetBytes([string]$text)}
function New-MqttString($text){$b=ConvertTo-MqttBytes $text;return [byte[]](@([byte]($b.Length -shr 8),[byte]($b.Length -band 255))+$b)}
function ConvertTo-MqttLength([int]$len){
 $out=@();do{$digit=$len % 128;$len=[math]::Floor($len/128);if($len -gt 0){$digit=$digit -bor 128};$out+=[byte]$digit}while($len -gt 0);return [byte[]]$out
}
function Send-MqttPacket($stream,[byte]$type,[byte[]]$payload){
 $packet=[byte[]](@($type)+(ConvertTo-MqttLength $payload.Length)+$payload)
 $stream.Write($packet,0,$packet.Length);$stream.Flush()
}
function Read-MqttExact($stream,[int]$count){
 $buf=New-Object byte[] $count;$got=0
 while($got -lt $count){$n=$stream.Read($buf,$got,$count-$got);if($n -le 0){throw 'mqtt_cerrado'};$got+=$n}
 return $buf
}
function Read-MqttPacket($stream){
 $first=(Read-MqttExact $stream 1)[0];$len=0;$mult=1
 do{$digit=(Read-MqttExact $stream 1)[0];$len+=($digit -band 127)*$mult;$mult*=128}while(($digit -band 128) -ne 0)
 $payload=if($len -gt 0){Read-MqttExact $stream $len}else{New-Object byte[] 0}
 return @{type=($first -shr 4);flags=($first -band 15);payload=$payload}
}
function Get-BambuStateLabel($state){
 switch(([string]$state).ToUpper()){
  'RUNNING' {return 'imprimiendo'}
  'PAUSE' {return 'pausada'}
  'PREPARE' {return 'preparando'}
  'SLICING' {return 'preparando'}
  'FINISH' {return 'terminada'}
  'FAILED' {return 'error'}
  'IDLE' {return 'en espera'}
  default {if($state){return ([string]$state).ToLower()}else{return 'sin estado'}}
 }
}
function Get-BambuPrinterStatus($p,$force=$false){
 $missing=@()
 if(-not $p.ip){$missing+='IP'}
 if(-not $p.serial){$missing+='serie'}
 if(-not $p.accessCode){$missing+='código de acceso'}
 $result=@{name=[string]$p.name;ip=[string]$p.ip;serial=[string]$p.serial;configured=($missing.Count -eq 0);missing=$missing;
  tcpReachable=$false;tcpMs=$null;tlsOk=$false;mqttAuth=$false;mqttReturnCode=$null;subscribed=$false;subackCode=$null;
  reportReceived=$false;lastReportAt='';topic='';connected=$false;state='';stateLabel='sin estado';printing=$false;
  percent=0;remainingMinutes=0;layer=0;totalLayer=0;file='';error='';errorDetail='';nextStep='';stage='configuración';
  checkedAt=(Get-Date).ToString('o');updatedAt=(Get-Date).ToString('o')}
 if($missing.Count -gt 0){
  $result.error='falta_'+(($missing -join '_') -replace ' ','_')
  $result.errorDetail='Falta '+($missing -join ', ')+'.'
  $result.nextStep='Completa IP, serie y código de acceso de la pantalla de la impresora y guarda.'
  return $result
 }
 $tcp=$null;$ssl=$null;$stage='red'
 try{
  $sw=[Diagnostics.Stopwatch]::StartNew()
  $tcp=[Net.Sockets.TcpClient]::new()
  $async=$tcp.BeginConnect([string]$p.ip,8883,$null,$null)
  if(-not $async.AsyncWaitHandle.WaitOne(1500)){
   $result.error='ip_no_alcanzable_puerto_8883';$result.stage='red'
   $result.errorDetail='La IP '+[string]$p.ip+' no respondió en el puerto 8883 en 1.5 segundos.'
   $result.nextStep='Revisa que la impresora esté encendida, en la misma red que la PC y que la IP sea la actual.'
   return $result
  }
  $tcp.EndConnect($async);$sw.Stop();$result.tcpReachable=$true;$result.tcpMs=[int]$sw.ElapsedMilliseconds
  $tcp.ReceiveTimeout=1500;$tcp.SendTimeout=2000;$tcp.NoDelay=$true
  $stage='TLS'
  $ssl=[Net.Security.SslStream]::new($tcp.GetStream(),$false,{$true})
  $ssl.ReadTimeout=1500;$ssl.WriteTimeout=2000
  $ssl.AuthenticateAsClient([string]$p.ip);$result.tlsOk=$true
  $stage='MQTT'
  $clientId='gerry-deck-'+[guid]::NewGuid().ToString('N').Substring(0,12)
  $connectPayload=[byte[]]((New-MqttString 'MQTT')+@([byte]4,[byte]0xC2,[byte]0,[byte]60)+(New-MqttString $clientId)+(New-MqttString 'bblp')+(New-MqttString ([string]$p.accessCode)))
  Send-MqttPacket $ssl 0x10 $connectPayload
  $connack=Read-MqttPacket $ssl
  if($connack.type -ne 2 -or $connack.payload.Length -lt 2){
   $result.error='mqtt_sin_connack';$result.stage='MQTT';$result.errorDetail='La impresora no devolvió CONNACK MQTT.'
   $result.nextStep='Revisa modo LAN/desarrollador y firmware.';return $result
  }
  $result.mqttReturnCode=[int]$connack.payload[1]
  if($result.mqttReturnCode -ne 0){
   $result.error='mqtt_auth_rechazada_'+$result.mqttReturnCode;$result.stage='MQTT'
   $result.errorDetail='MQTT rechazó la conexión con código '+$result.mqttReturnCode+'.'
   $result.nextStep='Revisa el código de acceso actual en la pantalla de la impresora; cambia si se regeneró.'
   return $result
  }
  $result.mqttAuth=$true;$result.connected=$true
  $serial=([string]$p.serial).Trim().ToUpper();$result.topic='device/'+$serial+'/report'
  $subPayload=[byte[]](@([byte]0,[byte]1)+(New-MqttString $result.topic)+@([byte]0))
  Send-MqttPacket $ssl 0x82 $subPayload
  $stage='suscripción'
  $req='{"pushing":{"sequence_id":"0","command":"pushall"}}'
  $pubPayload=[byte[]]((New-MqttString ('device/'+$serial+'/request'))+(ConvertTo-MqttBytes $req))
  Send-MqttPacket $ssl 0x30 $pubPayload
  $deadline=(Get-Date).AddSeconds($(if($force){6}else{3}));$print=@{};$lastTopic=''
  while((Get-Date) -lt $deadline){
   try{$packet=Read-MqttPacket $ssl}catch{
    if($print.Count -gt 0){break}
    if((Get-Date) -ge $deadline){break}
    continue
   }
   if($packet.type -eq 9 -and $packet.payload.Length -ge 3){
    $result.subackCode=[int]$packet.payload[2];$result.subscribed=($result.subackCode -ne 128);continue
   }
   if($packet.type -ne 3 -or $packet.payload.Length -lt 2){continue}
   $topicLen=($packet.payload[0] -shl 8)+$packet.payload[1];$offset=2+$topicLen
   if($offset -gt $packet.payload.Length){continue}
   $lastTopic=[Text.Encoding]::UTF8.GetString($packet.payload,2,$topicLen)
   if(($packet.flags -band 6) -ne 0){$offset+=2}
   if($offset -ge $packet.payload.Length){continue}
   $json=[Text.Encoding]::UTF8.GetString($packet.payload,$offset,$packet.payload.Length-$offset)
   try{$msg=$json|ConvertFrom-Json}catch{continue}
   if($msg.print){foreach($prop in $msg.print.PSObject.Properties){$print[$prop.Name]=$prop.Value}}
   if($print.ContainsKey('gcode_state') -or $print.ContainsKey('mc_percent')){
    $result.reportReceived=$true;$result.lastReportAt=(Get-Date).ToString('o')
    if($print.ContainsKey('gcode_state') -and $print.ContainsKey('mc_percent')){break}
   }
  }
  $result.stage='reporte'
  if($print.Count -eq 0 -or -not $result.reportReceived){
   $result.error='mqtt_ok_sin_reporte';$result.connected=$true
   $result.errorDetail='MQTT conectó, pero no llegó reporte de '+$result.topic+'.'
   $result.nextStep='Revisa que la serie sea exacta y activa modo LAN/desarrollador si tu firmware lo pide.'
   return $result
  }
  $result.state=[string]$print['gcode_state'];$result.stateLabel=Get-BambuStateLabel $result.state
  $result.printing=$result.state -in @('RUNNING','PAUSE','PREPARE','SLICING')
  if($print.ContainsKey('mc_percent')){$result.percent=[int]$print['mc_percent']}
  if($print.ContainsKey('mc_remaining_time')){$result.remainingMinutes=[int]$print['mc_remaining_time']}
  if($print.ContainsKey('layer_num')){$result.layer=[int]$print['layer_num']}
  if($print.ContainsKey('total_layer_num')){$result.totalLayer=[int]$print['total_layer_num']}
  $result.file=if($print['subtask_name']){[string]$print['subtask_name']}else{[string]$print['gcode_file']}
  $result.error='';$result.errorDetail='';$result.nextStep=''
  return $result
 }catch{
  $msg=$_.Exception.Message
  if($p.accessCode){$msg=$msg.Replace([string]$p.accessCode,'[código]')}
  $result.stage=$stage;$result.error='error_'+$stage.ToLower();$result.errorDetail=$msg
  $result.nextStep=if($stage -eq 'red'){'Revisa IP, misma red y que la impresora esté encendida.'}
   elseif($stage -eq 'TLS'){'El puerto abrió pero TLS falló; revisa modo LAN/desarrollador/firmware.'}
   else{'Revisa código de acceso, serie exacta y modo LAN/desarrollador.'}
  return $result
 }finally{
  try{if($ssl){$ssl.Close()}}catch{};try{if($tcp){$tcp.Close()}}catch{}
 }
}
function Get-BambuStatus($force=$false){
 if(-not $force -and $script:bambuCache -and ((Get-Date)-$script:bambuCacheAt).TotalSeconds -lt 30){return $script:bambuCache}
 $printers=@(Read-BambuConfig|ForEach-Object{Get-BambuPrinterStatus $_ $force})
 $out=@{ok=$true;printers=$printers;configPath=(Get-BambuConfigPath);updatedAt=(Get-Date).ToString('o')}
 $script:bambuCache=$out;$script:bambuCacheAt=Get-Date;return $out
}
function Test-BambuPrinter($obj){
 $saved=@(Read-BambuConfig);$p=$null
 if($obj -and $null -ne $obj.index -and [int]$obj.index -ge 0 -and [int]$obj.index -lt $saved.Count -and -not $obj.printer){$p=$saved[[int]$obj.index]}
 elseif($obj -and $obj.printer){
  $src=$obj.printer;$code=([string]$src.accessCode).Trim()
  if(-not $code){
   $prev=$saved|Where-Object{($src.serial -and $_.serial -eq ([string]$src.serial).Trim().ToUpper()) -or ($src.ip -and $_.ip -eq ([string]$src.ip).Trim())}|Select-Object -First 1
   if($prev){$code=[string]$prev.accessCode}
  }
  $p=@{name=([string]$src.name).Trim();ip=([string]$src.ip).Trim();serial=([string]$src.serial).Trim().ToUpper();accessCode=$code}
 }
 if(-not $p){return @{ok=$false;error='impresora_no_guardada';errorDetail='Guarda la impresora antes de probarla.'}}
 $status=Get-BambuPrinterStatus $p $true
 $script:bambuCache=$null
 return @{ok=$true;printer=$status;configPath=(Get-BambuConfigPath);updatedAt=(Get-Date).ToString('o')}
}

function Send($res,$bytes,$type){$res.ContentType=$type;$res.Headers.Add('Cache-Control','no-store');$res.OutputStream.Write($bytes,0,$bytes.Length);$res.Close()}
function Json($res,$obj){Send $res ([Text.Encoding]::UTF8.GetBytes(($obj|ConvertTo-Json -Depth 6))) 'application/json'}
function Handle-DeckRequest($ctx){
 $req=$ctx.Request;$res=$ctx.Response;$path=$req.Url.AbsolutePath
 # v5.9: carpeta de fotos siempre desde config (cada worker es independiente)
 $photoFolder=Join-Path $env:USERPROFILE 'Documents\phone box'
 if(Test-Path $configPath){try{$c=Get-Content $configPath -Raw|ConvertFrom-Json;if($c.photoFolder){$photoFolder=$c.photoFolder}}catch{}}
 try{
  switch($path){
   '/' {Send $res ([IO.File]::ReadAllBytes($panel)) 'text/html; charset=utf-8'}
   '/avatar.mp4' {Send $res ([IO.File]::ReadAllBytes((Join-Path (Split-Path -Parent $root) 'avatar.mp4'))) 'video/mp4'}
   '/photos.json' {$files=@(Get-ChildItem $photoFolder -Recurse -File -Include *.jpg,*.jpeg,*.png,*.webp | ForEach-Object {$_.FullName.Substring($photoFolder.Length).TrimStart('\')})
     Json $res @{folder=$photoFolder;photos=$files}}
   '/photo' {$name=$req.QueryString['name'];$full=Join-Path $photoFolder $name
     if($full.StartsWith($photoFolder) -and (Test-Path $full)){Send $res ([IO.File]::ReadAllBytes($full)) 'image/jpeg'}else{$res.StatusCode=404;$res.Close()}}
   '/set-folder' {$path=$req.QueryString['path']
     if($path -and (Test-Path $path -PathType Container)){$photoFolder=$path
       $cfg=@{};if(Test-Path $configPath){try{$cfg=Get-Content $configPath -Raw|ConvertFrom-Json}catch{}}
       $cfg|Add-Member -NotePropertyName photoFolder -NotePropertyValue $photoFolder -Force
       $cfg|ConvertTo-Json -Depth 6|Out-File $configPath -Encoding utf8
       $n=@(Get-ChildItem $photoFolder -Recurse -File -Include *.jpg,*.jpeg,*.png,*.webp).Count
       Json $res @{ok=$true;folder=$photoFolder;photos=$n}}
     else{Json $res @{ok=$false;error='folder_not_found'}}}
   '/choose-folder' {Remove-Item "$root\folder.txt" -ErrorAction SilentlyContinue
     $chooser=Join-Path $root 'chooser.ps1'
     @'
Add-Type -AssemblyName System.Windows.Forms
$d=New-Object System.Windows.Forms.FolderBrowserDialog
$d.Description='Elige la carpeta de fotos para el porta retrato'
$d.ShowNewFolderButton=$true
$f=New-Object System.Windows.Forms.Form
$f.TopMost=$true;$f.Width=1;$f.Height=1;$f.StartPosition='CenterScreen';$f.Show()
if($d.ShowDialog($f) -eq 'OK'){$d.SelectedPath|Out-File (Join-Path $PSScriptRoot 'folder.txt') -Encoding utf8}
$f.Close()
'@|Out-File $chooser -Encoding utf8
     Start-Process powershell -ArgumentList '-STA','-ExecutionPolicy','Bypass','-WindowStyle','Normal','-File',$chooser -Wait
     if(Test-Path "$root\folder.txt"){$sel=(Get-Content "$root\folder.txt" -Raw).Trim()
       if($sel -and (Test-Path $sel -PathType Container)){$photoFolder=$sel
         $cfg=@{};if(Test-Path $configPath){try{$cfg=Get-Content $configPath -Raw|ConvertFrom-Json}catch{}}
         $cfg|Add-Member -NotePropertyName photoFolder -NotePropertyValue $photoFolder -Force
         $cfg|ConvertTo-Json -Depth 6|Out-File $configPath -Encoding utf8
         Json $res @{ok=$true;folder=$photoFolder}}
       else{Json $res @{ok=$false;error='cancelled'}}}
     else{Json $res @{ok=$false;error='cancelled'}}}
   '/open' {$url=$req.QueryString['url'];if($url -match '^https://'){Start-Process $url};Json $res @{ok=$true}}
   '/app' {switch($req.QueryString['name']){'Files'{Start-Process explorer.exe}'Calculator'{Start-Process calc.exe}'Settings'{Start-Process 'ms-settings:'}'Task Manager'{Start-Process taskmgr.exe}};Json $res @{ok=$true}}
   '/control' {$act=$req.QueryString['action']
     if($act -eq 'mute' -or $act -eq 'unmute'){$r=Set-PCMute ($act -eq 'mute');Json $res @{ok=$r.ok;action=$act;muted=$r.muted;how=$r.how;error=$r.error}}
     else{switch($act){
      'lock'{rundll32.exe user32.dll,LockWorkStation}
      'screen_off'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);' -Name W -PassThru)::SendMessage(-1,0x0112,0xF170,2)}
      'screen_on'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W2 -PassThru)::SendMessage(-1,0x0112,0xF170,-1);(Add-Type '[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W3 -PassThru)::mouse_event(1,1,1,0,0)}
      'shutdown'{shutdown.exe /s /t 5}'restart'{shutdown.exe /r /t 5}}
     Json $res @{ok=$true}}}
   '/volume' {$level=[int]$req.QueryString['level'];$unmute=($req.QueryString['unmute'] -eq '1')
     $r=Set-PCVolume $level $unmute;Json $res @{ok=$r.ok;level=$r.level;muted=$r.muted;how=$r.how;error=$r.error}}
   '/spotify' {$a=$req.QueryString['action'];$q=$req.QueryString['query']
     # Teclas multimedia reales Windows (VK_MEDIA_*) + app Spotify, nunca navegador
     if(-not ([System.Management.Automation.PSTypeName]'MediaKey').Type){
       Add-Type '[DllImport("user32.dll")]public static extern void keybd_event(byte bVk,byte bScan,uint dwFlags,UIntPtr dwExtraInfo);' -Name MediaKey -Namespace Win32}
     function Send-MediaKey($vk){[Win32.MediaKey]::keybd_event($vk,0,0,[UIntPtr]::Zero);Start-Sleep -Milliseconds 60;[Win32.MediaKey]::keybd_event($vk,0,2,[UIntPtr]::Zero)}

     function Open-SpotifyUri($uri){
       $exe=Join-Path $env:APPDATA 'Spotify\Spotify.exe'
       if(Test-Path $exe){Start-Process $exe -ArgumentList "--uri=$uri";return 'spotify-exe'}
       Start-Process $uri;return 'protocol'}
     $spError='';$spHow='';$spRecovered=$false;$spConfirmed=$null;$spPlaying=$null
     switch($a){
      'recover'{$r=Recover-Spotify;$spRecovered=$r.recovered;if(-not $r.ok){$spError='spotify_no_responde'};$spHow='recover'}
      'ensure_play'{$r=Ensure-SpotifyState $true;$spRecovered=$r.recovered;$spConfirmed=$r.confirmed;$spPlaying=$r.playing;if(-not $r.ok){$spError=$r.error};$spHow='ensure_play'}
      'ensure_pause'{$r=Ensure-SpotifyState $false;$spRecovered=$r.recovered;$spConfirmed=$r.confirmed;$spPlaying=$r.playing;if(-not $r.ok){$spError=$r.error};$spHow='ensure_pause'}
      'play'{$r=Ensure-SpotifyState $true;$spRecovered=$r.recovered;$spConfirmed=$r.confirmed;$spPlaying=$r.playing;if(-not $r.ok){$spError=$r.error}}
      'pause'{$r=Ensure-SpotifyState $false;$spRecovered=$r.recovered;$spConfirmed=$r.confirmed;$spPlaying=$r.playing;if(-not $r.ok){$spError=$r.error}}
      'toggle'{Send-MediaKey 0xB3}
      'next'{Send-MediaKey 0xB0}
      'prev'{Send-MediaKey 0xB1}
      'stop'{Send-MediaKey 0xB2}
      'open'{$r=Recover-Spotify;$spRecovered=$r.recovered;try{$spHow=Open-SpotifyUri 'spotify:'}catch{$spError=$_.Exception.Message}}
      'search'{if($q){try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString($q))}catch{$spError=$_.Exception.Message}}}
      'play_uri'{$title=$req.QueryString['title'];$artist=$req.QueryString['artist']
       if($q -match '^spotify:track:[A-Za-z0-9]{22}$'){
         try{$spHow=Open-SpotifyUri $q}catch{$spError=$_.Exception.Message
           try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString("$title $artist"))}catch{$spError=$_.Exception.Message}}}
       elseif($title){try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString("$title $artist"))}catch{$spError=$_.Exception.Message}}
       else{$spError='uri_invalida'}}
      default{Start-Process 'spotify:'}}
     Json $res @{ok=($spError -eq '' -or $null -eq $spError);action=$a;target='spotify-app-pc';how=$spHow;recovered=$spRecovered;confirmed=$spConfirmed;playing=$spPlaying;error=$spError}}
   '/now-playing' {if($DeckShared -and $DeckShared.npBody -and ((Get-Date)-$DeckShared.npAt).TotalSeconds -lt 3){Json $res $DeckShared.npBody;return}
     $body=@{title='';artist='';album='';status='';playing=$false;source='';cover='';position=0;duration=0;sessions=0;error=''}
     try{
      Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
      # Await WinRT IAsyncOperation<T> correctamente en Windows PowerShell 5.1
      function Await-WinRT($op,$type){
        $asTask=[System.WindowsRuntimeSystemExtensions].GetMethods()|Where-Object{$_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1}|Select-Object -First 1
        $task=$asTask.MakeGenericMethod($type).Invoke($null,@($op))
        $task.Wait();return $task.Result}
      $mgrType=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]
      $mgr=Await-WinRT ($mgrType::RequestAsync()) $mgrType
      $sessions=@($mgr.GetSessions());$body.sessions=$sessions.Count
      $best=$null;$bestScore=-1;$bestProps=$null;$bestInfo=$null
      foreach($cand in $sessions){
        try{
          $props=Await-WinRT ($cand.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,Windows.Media.Control,ContentType=WindowsRuntime])
          $info=$cand.GetPlaybackInfo();$score=0
          if($cand.SourceAppUserModelId -match 'spotify'){$score+=100}
          if([int]$info.PlaybackStatus -eq 4){$score+=50}
          if($props.Title){$score+=20}
          if($props.Artist){$score+=5}
          if($score -gt $bestScore){$bestScore=$score;$best=$cand;$bestProps=$props;$bestInfo=$info}
        }catch{}
      }
      if(-not $best -or -not $bestProps.Title){
        $cur=$mgr.GetCurrentSession()
        if($cur){try{$cp=Await-WinRT ($cur.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,Windows.Media.Control,ContentType=WindowsRuntime])
          if($cp.Title){$best=$cur;$bestProps=$cp;$bestInfo=$cur.GetPlaybackInfo()}}catch{}}
      }
      if($best -and $bestProps.Title){
        $cover='';$coverKey="$($bestProps.Title)|$($bestProps.Artist)"
        if($script:coverKey -eq $coverKey -and $script:coverData){$cover=$script:coverData}
        elseif($bestProps.Thumbnail){try{
          $stream=Await-WinRT ($bestProps.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType,Windows.Storage.Streams,ContentType=WindowsRuntime])
          $netStream=[System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream)
          $ms=New-Object System.IO.MemoryStream;$netStream.CopyTo($ms)
          $mime=$stream.ContentType;if(-not $mime){$mime='image/jpeg'}
          $cover='data:'+$mime+';base64,'+[Convert]::ToBase64String($ms.ToArray())
          $script:coverKey=$coverKey;$script:coverData=$cover}catch{}}
        $pos=0;$dur=0;try{$tl=$best.GetTimelineProperties();$pos=$tl.Position.TotalSeconds;$dur=$tl.EndTime.TotalSeconds}catch{}
        $st=[int]$bestInfo.PlaybackStatus
        $body=@{title=[string]$bestProps.Title;artist=[string]$bestProps.Artist;album=[string]$bestProps.AlbumTitle;status=$st;playing=($st -eq 4);source=[string]$best.SourceAppUserModelId;cover=$cover;position=$pos;duration=$dur;sessions=$sessions.Count;error=''}
      }
     }catch{$body.error=$_.Exception.Message}
     if(-not $body.title){
       # Fallback: titulo de ventana de Spotify app PC
       try{$win=Get-Process Spotify -ErrorAction SilentlyContinue|Where-Object{$_.MainWindowTitle -and $_.MainWindowTitle -notmatch '^Spotify( Premium| Free)?$'}|Select-Object -First 1
         if($win){$wt=$win.MainWindowTitle
           if($wt -match '^(.+?)\s+-\s+(.+)$'){$body.artist=$Matches[1].Trim();$body.title=$Matches[2].Trim()}
           else{$body.title=$wt}
           $body.status=4;$body.playing=$true;$body.source='SpotifyWindowTitle'}
       }catch{}
     }
     if($DeckShared){$DeckShared.npBody=$body;$DeckShared.npAt=Get-Date}
     Json $res $body}
   '/speak' {$text=$req.QueryString['text'];if($text){Start-Process powershell -WindowStyle Hidden -ArgumentList '-Command',("Add-Type -AssemblyName System.Speech;`$v=New-Object System.Speech.Synthesis.SpeechSynthesizer;`$v.Rate=0;`$v.Speak([uri]::UnescapeDataString('"+[uri]::EscapeDataString($text)+"'))")};Json $res @{ok=$true}}
   '/update' {$base='https://raw.githubusercontent.com/GerryCreative/gerry-deck/main';$v=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
     try{Invoke-WebRequest "$base/index.html?v=$v" -OutFile $panel -UseBasicParsing
       Invoke-WebRequest "$base/ajustes.html?v=$v" -OutFile (Join-Path (Split-Path -Parent $root) 'ajustes.html') -UseBasicParsing
       $html=Get-Content $panel -Raw;$ver='';if($html -match 'Gerry Deck (v[0-9.]+)'){$ver=$matches[1]}
       Json $res @{ok=$true;version=$ver;updated=$true}}
     catch{Json $res @{ok=$false;error=$_.Exception.Message}}}

   '/inbox' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd()
      try{$item=$body|ConvertFrom-Json}catch{$item=@{text=$body}}
      $items=@();if(Test-Path $inboxPath){try{$old=Get-Content $inboxPath -Raw|ConvertFrom-Json;if($old.messages){$items=@($old.messages)}elseif($old -is [array]){$items=@($old)}}catch{}}
      if(-not ($items | Where-Object {$_.id -eq $item.id})){$items+=@($item)}
      @{messages=@($items | Select-Object -Last 50);updatedAt=(Get-Date).ToString('o')}|ConvertTo-Json -Depth 8|Out-File $inboxPath -Encoding utf8
      # Publicar a phonebox-muse si gh esta autenticado en la PC; si no, queda en agente/config para Ajustes/cron
      $published=$false
      try{$gh=Get-Command gh -ErrorAction SilentlyContinue;if($gh){$b64=[Convert]::ToBase64String([IO.File]::ReadAllBytes($inboxPath));$sha='';try{$sha=(gh api repos/GerryCreative/phonebox-muse/contents/inbox.json --jq .sha 2>$null)}catch{};$args=@('api','-X','PUT','repos/GerryCreative/phonebox-muse/contents/inbox.json','-f','message=Inbox deck Muse','-f',"content=$b64");if($sha){$args+=@('-f',"sha=$sha")};gh @args 2>$null|Out-Null;if($LASTEXITCODE -eq 0){$published=$true}}}catch{}
      Json $res @{ok=$true;id=$item.id;published=$published}}
     elseif(Test-Path $inboxPath){Send $res ([IO.File]::ReadAllBytes($inboxPath)) 'application/json'}else{Json $res @{messages=@()}}}
   '/camera-id' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json;$id=[string]$obj.id}catch{$id=''};if($id -match '^gerry-deck-cam-[0-9a-f]{32}$'){$id|Out-File $cameraIdPath -Encoding ascii -NoNewline;Json $res @{ok=$true;id=$id}}else{Json $res @{ok=$false}}}
     elseif(Test-Path $cameraIdPath){$id=(Get-Content $cameraIdPath -Raw).Trim();Json $res @{id=$id}}else{Json $res @{id=''}}}
   '/ollama/status' {$model=$req.QueryString['model'];Json $res (Get-OllamaStatus $model)}
   '/ollama/chat' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Invoke-OllamaChat $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/ollama/warm' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Invoke-OllamaWarm $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/tts/status' {$ks=Get-KokoroStatus;if(-not $ks.ok){Start-KokoroWorkerAsync};Json $res $ks}
   '/tts/prewarm' {Json $res (Start-KokoroPrewarm)}
   '/tts' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Invoke-KokoroTts $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/deck-error' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Save-DeckError $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/storage/status' {Json $res (Get-DeckStorage)}
   '/storage/save-memory' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Save-DeckMemory $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/bambu/status' {Json $res (Get-BambuStatus ($req.QueryString['force'] -eq '1'))}
   '/bambu/test' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Test-BambuPrinter $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
   '/bambu/config' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Save-BambuConfig $obj)}else{Json $res (Get-BambuPublicConfig)}}
   '/config' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();
      try{$obj=$body|ConvertFrom-Json;if(-not $obj.version){$obj|Add-Member -NotePropertyName version -NotePropertyValue ([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) -Force}
      $obj|Add-Member -NotePropertyName updatedAt -NotePropertyValue (Get-Date).ToString('o') -Force
      $body=$obj|ConvertTo-Json -Depth 8}catch{}
      $body|Out-File $configPath -Encoding utf8;Json $res @{ok=$true;version=$obj.version}}
     elseif(Test-Path $configPath){Send $res ([IO.File]::ReadAllBytes($configPath)) 'application/json'}else{Json $res @{}}}
   default {$res.StatusCode=404;$res.Close()}
  }
 }catch{try{$res.StatusCode=500;$res.Close()}catch{}}
}
if($Worker){return}
# v5.9: agente concurrente con pool de runspaces. Una peticion lenta
# (Ollama, Kokoro, Bambu, Spotify) ya no bloquea a las demas.
$DeckShared=[hashtable]::Synchronized(@{npBody=$null;npAt=[datetime]::MinValue})
$listener=[Net.HttpListener]::new();$listener.Prefixes.Add('http://127.0.0.1:8766/');$listener.Start()
Write-Host 'Gerry Deck v6.0 en http://127.0.0.1:8766/ (agente concurrente)'
$pool=[runspacefactory]::CreateRunspacePool(2,8)
try{$pool.ApartmentState='STA'}catch{}
try{$pool.ThreadOptions='ReuseThread'}catch{}
$pool.Open()
$jobs=New-Object System.Collections.ArrayList
while($listener.IsListening){
 $ctx=$listener.GetContext()
 $ps=[powershell]::Create();$ps.RunspacePool=$pool
 [void]$ps.AddScript({param($ctx,$agentPath,$shared)
   $global:DeckShared=$shared
   if(-not (Get-Command Handle-DeckRequest -ErrorAction SilentlyContinue)){. $agentPath -Worker}
   Handle-DeckRequest $ctx
 }).AddArgument($ctx).AddArgument($script:DeckAgentPath).AddArgument($DeckShared)
 $handle=$ps.BeginInvoke()
 [void]$jobs.Add(@{ps=$ps;handle=$handle})
 for($i=$jobs.Count-1;$i -ge 0;$i--){
  if($jobs[$i].handle.IsCompleted){
   try{$jobs[$i].ps.EndInvoke($jobs[$i].handle)}catch{}
   $jobs[$i].ps.Dispose();$jobs.RemoveAt($i)
  }
 }
}
