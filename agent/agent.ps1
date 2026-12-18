param([switch]$Worker)
# Gerry Deck Agent v7.7 concurrente — USB local y Wi-Fi LAN con token privado
$script:DeckAgentPath=$MyInvocation.MyCommand.Path
$ErrorActionPreference='SilentlyContinue'
$root=Split-Path -Parent $MyInvocation.MyCommand.Path
$panel=Join-Path (Split-Path -Parent $root) 'index.html'
$configPath=Join-Path $root 'config.json'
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
function Get-PCMute(){try{return [GerryAudio]::GetMute()}catch{return $null}}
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


# Spotify completo: OAuth PKCE local, tokens solo en la PC
$spotifyAuthPath=Join-Path $root 'spotify-auth.json'
function Get-SpotifyAuth{try{if(Test-Path $spotifyAuthPath){return Get-Content $spotifyAuthPath -Raw|ConvertFrom-Json}}catch{};return $null}
function Save-SpotifyAuth($o){$o|ConvertTo-Json -Depth 5|Out-File $spotifyAuthPath -Encoding utf8}
function New-SpotifyVerifier{$b=New-Object byte[] 48;[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b);return [Convert]::ToBase64String($b).TrimEnd('=').Replace('+','-').Replace('/','_')}
function Get-SpotifyChallenge($v){$sha=[Security.Cryptography.SHA256]::Create();$h=$sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($v));return [Convert]::ToBase64String($h).TrimEnd('=').Replace('+','-').Replace('/','_')}
function Invoke-SpotifyToken($body){
 $auth=Get-SpotifyAuth;if(-not $auth -or -not $auth.clientId){throw 'spotify_sin_client_id'}
 $body.client_id=[string]$auth.clientId
 return Invoke-RestMethod -Method Post -Uri 'https://accounts.spotify.com/api/token' -Body $body -ContentType 'application/x-www-form-urlencoded' -TimeoutSec 20}
function Get-SpotifyAccessToken{
 $auth=Get-SpotifyAuth;if(-not $auth -or -not $auth.refreshToken){throw 'spotify_no_conectado'}
 if($auth.accessToken -and $auth.expiresAt -and ([DateTime]::Parse([string]$auth.expiresAt) -gt (Get-Date).AddMinutes(2))){return [string]$auth.accessToken}
 $tok=Invoke-SpotifyToken @{grant_type='refresh_token';refresh_token=[string]$auth.refreshToken}
 $auth|Add-Member accessToken $tok.access_token -Force
 $auth|Add-Member expiresAt (Get-Date).AddSeconds([int]$tok.expires_in).ToString('o') -Force
 if($tok.refresh_token){$auth|Add-Member refreshToken $tok.refresh_token -Force}
 Save-SpotifyAuth $auth;return [string]$tok.access_token}
function Invoke-SpotifyApi($method,$path,$body){
 $token=Get-SpotifyAccessToken;$headers=@{Authorization="Bearer $token"}
 $args=@{Method=$method;Uri=('https://api.spotify.com/v1'+$path);Headers=$headers;TimeoutSec=20}
 if($null -ne $body){$args.Body=($body|ConvertTo-Json -Depth 6);$args.ContentType='application/json'}
 try{return Invoke-RestMethod @args}catch{
  $status=0;try{$status=[int]$_.Exception.Response.StatusCode}catch{}
  if($status -eq 204){return @{ok=$true}}
  throw}}
function Get-SpotifyPcDevice{
 $d=Invoke-SpotifyApi 'Get' '/me/player/devices' $null
 $dev=@($d.devices)|Where-Object{$_.type -eq 'COMPUTER'}|Select-Object -First 1
 if(-not $dev){$dev=@($d.devices)|Where-Object{$_.is_active}|Select-Object -First 1}
 return $dev}
function Search-SpotifyPlay($query,$kind){
 Recover-Spotify|Out-Null;Start-Sleep -Milliseconds 700
 $type=switch($kind){'artist'{'artist'}'album'{'album'}'playlist'{'playlist'}default{'track,artist,album,playlist'}}
 $q=[uri]::EscapeDataString($query)
 $r=Invoke-SpotifyApi 'Get' "/search?q=$q&type=$type&limit=10&market=MX" $null
 $item=$null;$context=$null;$label=''
 if($kind -eq 'artist' -and $r.artists.items.Count){$item=$r.artists.items[0];$context=$item.uri;$label=$item.name}
 elseif($kind -eq 'album' -and $r.albums.items.Count){$item=$r.albums.items[0];$context=$item.uri;$label=$item.name+' — '+$item.artists[0].name}
 elseif($kind -eq 'playlist' -and $r.playlists.items.Count){$item=@($r.playlists.items|Where-Object{$_})[0];$context=$item.uri;$label=$item.name}
 elseif($r.tracks -and $r.tracks.items.Count){$item=$r.tracks.items[0];$label=$item.name+' — '+$item.artists[0].name}
 elseif($r.artists -and $r.artists.items.Count){$item=$r.artists.items[0];$context=$item.uri;$label=$item.name}
 if(-not $item){return @{ok=$false;error='sin_resultados';query=$query}}
 $dev=Get-SpotifyPcDevice;if(-not $dev){return @{ok=$false;error='spotify_pc_no_visible';found=$label}}
 $body=@{}
 if($context){$body.context_uri=$context}else{$body.uris=@($item.uri)}
 Invoke-SpotifyApi 'Put' ("/me/player/play?device_id="+$dev.id) $body|Out-Null
 Start-Sleep -Milliseconds 900;$st=Get-PlaybackState
 return @{ok=$true;found=$label;uri=$item.uri;device=$dev.name;playing=$st.playing;title=$st.title;artist=$st.artist}}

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
 foreach($sub in @('','memoria','respaldo')){
  $dir=if($sub){Join-Path $root $sub}else{$root}
  New-Item -ItemType Directory -Force $dir | Out-Null
 }
 return @{ok=$true;connected=$connected;root=$root;fallback=(-not $connected);detected=$detected;
  aviso=$(if($connected){'Disco externo conectado: datos del deck en '+$root}else{'Disco externo no conectado: uso respaldo en la PC y aviso en el deck.'})}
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
 $savedAt=(Get-Date).ToString('o');return @{ok=$true;version='7.7';updatedAt=$savedAt;count=$clean.Count;printers=@($clean|ForEach-Object{@{name=$_.name;ip=$_.ip;serial=$_.serial;accessCodeSet=[bool]$_.accessCode}});stored=$path}
}
function Get-BambuPublicConfig{
 $path=Get-BambuConfigPath;$updatedAt='';if(Test-Path $path){try{$updatedAt=[string](Get-Content $path -Raw|ConvertFrom-Json).updatedAt}catch{}};return @{ok=$true;version='7.7';updatedAt=$updatedAt;stored=$path;printers=@(Read-BambuConfig|ForEach-Object{@{name=[string]$_.name;ip=[string]$_.ip;serial=[string]$_.serial;accessCodeSet=[bool]$_.accessCode}})}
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


function Get-DeckWifiToken {
 $tokenPath=Join-Path $root 'wifi-token.txt'
 if(Test-Path $tokenPath){$t=(Get-Content $tokenPath -Raw).Trim();if($t.Length -ge 32){return $t}}
 $bytes=New-Object byte[] 32
 [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
 $t=[Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
 Set-Content -Path $tokenPath -Value $t -Encoding ascii -NoNewline
 return $t
}
function Get-DeckLanIp {
 try{
  $ips=Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
   $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.PrefixOrigin -ne 'WellKnown'
  } | Sort-Object @{Expression={if($_.InterfaceAlias -match 'Wi-Fi|Wireless|WLAN'){0}else{1}}},InterfaceMetric
  if($ips){return [string]$ips[0].IPAddress}
 }catch{}
 return $null
}

function Send($res,$bytes,$type){$res.ContentType=$type;$res.Headers.Add('Cache-Control','no-store');$res.Headers.Add('Access-Control-Allow-Origin','*');$res.Headers.Add('Access-Control-Allow-Headers','Content-Type,X-Deck-Token');$res.Headers.Add('Access-Control-Allow-Methods','GET,POST,OPTIONS');$res.OutputStream.Write($bytes,0,$bytes.Length);$res.Close()}
function Json($res,$obj){Send $res ([Text.Encoding]::UTF8.GetBytes(($obj|ConvertTo-Json -Depth 6))) 'application/json'}
function Handle-DeckRequest($ctx){
 $req=$ctx.Request;$res=$ctx.Response;$path=$req.Url.AbsolutePath
 if($req.HttpMethod -eq 'OPTIONS'){$res.StatusCode=204;$res.Headers.Add('Access-Control-Allow-Origin','*');$res.Headers.Add('Access-Control-Allow-Headers','Content-Type,X-Deck-Token');$res.Headers.Add('Access-Control-Allow-Methods','GET,POST,OPTIONS');$res.Close();return}
 $remoteIp=$req.RemoteEndPoint.Address.ToString()
 $isLoopback=($remoteIp -eq '127.0.0.1' -or $remoteIp -eq '::1')
 $wifiToken=Get-DeckWifiToken
 $givenToken=$req.Headers['X-Deck-Token']
 if(-not $givenToken){$givenToken=$req.QueryString['token']}
 if(-not $givenToken -and $req.Cookies['deck_token']){$givenToken=$req.Cookies['deck_token'].Value}
 if(-not $isLoopback -and $givenToken -ne $wifiToken){$res.StatusCode=401;Json $res @{ok=$false;error='wifi_token_requerido'};return}
 if(-not $isLoopback -and $path -eq '/'){$res.Headers.Add('Set-Cookie',"deck_token=$wifiToken; Path=/; HttpOnly; SameSite=Lax")}
 # v5.9: carpeta de fotos siempre desde config (cada worker es independiente)
 $photoFolder=Join-Path $env:USERPROFILE 'Documents\phone box'
 if(Test-Path $configPath){try{$c=Get-Content $configPath -Raw|ConvertFrom-Json;if($c.photoFolder){$photoFolder=$c.photoFolder}}catch{}}
 try{
  switch($path){
   '/' {Send $res ([IO.File]::ReadAllBytes($panel)) 'text/html; charset=utf-8'}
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
   '/wifi-info' {if($isLoopback){Json $res @{ok=$true;ip=(Get-DeckLanIp);token=$wifiToken;port=8766}}else{$res.StatusCode=403;Json $res @{ok=$false;error='solo_usb'}}}
   '/smartlife/setup' {$cfg=@{deviceId=$req.QueryString['device_id'];localKey=$req.QueryString['local_key'];ip=$req.QueryString['ip']};$cfg|ConvertTo-Json|Out-File (Join-Path $root 'smartlife.json') -Encoding utf8;Json $res @{ok=$true}}
   '/smartlife/status' {$f=Join-Path $root 'smartlife.json';Json $res @{ok=$true;configured=(Test-Path $f)}}
   '/smartlife/command' {$act=$req.QueryString['action'];$mins=[int]$req.QueryString['minutes']
     $job=@{id=[guid]::NewGuid().ToString();action=$act;minutes=$mins;runAt=(Get-Date).AddMinutes($mins).ToString('o')}
     $job|ConvertTo-Json|Out-File (Join-Path $root 'smartlife-timer.json') -Encoding utf8
     if($mins -gt 0){Start-Job -ScriptBlock {param($m,$a,$r) Start-Sleep -Seconds ($m*60); try{Invoke-RestMethod "http://127.0.0.1:8766/smartlife/execute?action=$a" -TimeoutSec 10}catch{}} -ArgumentList $mins,$act,$root|Out-Null}
     else{try{Invoke-RestMethod "http://127.0.0.1:8766/smartlife/execute?action=$act" -TimeoutSec 10|Out-Null}catch{}}
     if($act -eq 'charge'){try{Invoke-RestMethod 'http://127.0.0.1:8766/smartlife/execute?action=on' -TimeoutSec 10|Out-Null}catch{}
       Start-Job -ScriptBlock {param($m) Start-Sleep -Seconds ($m*60); try{Invoke-RestMethod 'http://127.0.0.1:8766/smartlife/execute?action=off' -TimeoutSec 10}catch{}} -ArgumentList $mins|Out-Null}
     Json $res @{ok=$true;timer=$job}}
   '/smartlife/execute' {$act=$req.QueryString['action'];$f=Join-Path $root 'smartlife.json';$done=$false;$err=''
     if(Test-Path $f){try{$cfg=Get-Content $f -Raw|ConvertFrom-Json
       $py="import tinytuya,sys; d=tinytuya.OutletDevice(sys.argv[1],sys.argv[2],sys.argv[3]); d.set_version(3.3); d.turn_on() if sys.argv[4]=='on' else d.turn_off()"
       python -c $py $cfg.deviceId $cfg.ip $cfg.localKey $act; $done=($LASTEXITCODE -eq 0)}catch{$err=$_.Exception.Message}}
     Json $res @{ok=$done;action=$act;error=$err}}
   '/multimedia-command' {$mmPath=Join-Path $root 'multimedia-command.json'
     if($req.QueryString['action']){$cmd=@{id=[guid]::NewGuid().ToString();action=$req.QueryString['action'];app=$req.QueryString['app'];query=$req.QueryString['query'];ts=(Get-Date).ToString('o')}
      $cmd|ConvertTo-Json|Out-File $mmPath -Encoding utf8;Json $res @{ok=$true;command=$cmd}}
     elseif(Test-Path $mmPath){try{Json $res (Get-Content $mmPath -Raw|ConvertFrom-Json)}catch{Json $res @{id=''}}}
     else{Json $res @{id=''}}}
   '/ping' {Json $res @{ok=$true;version='7.7';transport=$(if($isLoopback){'USB'}else{'Wi-Fi'});muted=(Get-PCMute);time=(Get-Date).ToString('o')}}
   '/open' {$url=$req.QueryString['url'];if($url -match '^https://'){Start-Process $url};Json $res @{ok=$true}}
   '/app' {switch($req.QueryString['name']){'Files'{Start-Process explorer.exe}'Calculator'{Start-Process calc.exe}'Settings'{Start-Process 'ms-settings:'}'Task Manager'{Start-Process taskmgr.exe}};Json $res @{ok=$true}}
   '/control' {$act=$req.QueryString['action']
     try{
     if($act -eq 'mute' -or $act -eq 'unmute'){$r=Set-PCMute ($act -eq 'mute');Json $res @{ok=$r.ok;action=$act;muted=$r.muted;how=$r.how;error=$r.error}}
     elseif($act -in @('lock','screen_off','screen_on','shutdown','restart')){switch($act){
      'lock'{rundll32.exe user32.dll,LockWorkStation}
      'screen_off'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);' -Name W -PassThru)::SendMessage(-1,0x0112,0xF170,2)}
      'screen_on'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W2 -PassThru)::SendMessage(-1,0x0112,0xF170,-1);(Add-Type '[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W3 -PassThru)::mouse_event(1,1,1,0,0)}
      'shutdown'{shutdown.exe /s /t 5}'restart'{shutdown.exe /r /t 5}}
     Json $res @{ok=$true;action=$act}}
     else{Json $res @{ok=$false;action=$act;error='accion_no_conocida'}}
     }catch{Json $res @{ok=$false;action=$act;error=$_.Exception.Message}}}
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

   '/spotify/status' {$auth=Get-SpotifyAuth;Json $res @{ok=$true;configured=[bool]($auth -and $auth.clientId);connected=[bool]($auth -and $auth.refreshToken);redirect='http://127.0.0.1:8766/spotify/callback'}}
   '/spotify/setup' {$cid=$req.QueryString['client_id'];if($cid -match '^[A-Za-z0-9]{20,64}$'){$auth=Get-SpotifyAuth;if(-not $auth){$auth=@{}};$auth|Add-Member clientId $cid -Force;Save-SpotifyAuth $auth;Json $res @{ok=$true}}else{Json $res @{ok=$false;error='client_id_invalido'}}}
   '/spotify/login' {$auth=Get-SpotifyAuth;if(-not $auth -or -not $auth.clientId){Json $res @{ok=$false;error='falta_client_id'}}
     else{$verifier=New-SpotifyVerifier;$state=New-SpotifyVerifier
      $auth|Add-Member verifier $verifier -Force;$auth|Add-Member state $state -Force;Save-SpotifyAuth $auth
      $scope='user-read-playback-state user-modify-playback-state user-read-currently-playing user-library-read user-library-modify playlist-read-private playlist-read-collaborative user-top-read'
      $url='https://accounts.spotify.com/authorize?response_type=code&client_id='+[uri]::EscapeDataString([string]$auth.clientId)+'&scope='+[uri]::EscapeDataString($scope)+'&redirect_uri='+[uri]::EscapeDataString('http://127.0.0.1:8766/spotify/callback')+'&code_challenge_method=S256&code_challenge='+(Get-SpotifyChallenge $verifier)+'&state='+$state
      Start-Process $url;Json $res @{ok=$true;opened=$true}}}
   '/spotify/callback' {$code=$req.QueryString['code'];$state=$req.QueryString['state'];$auth=Get-SpotifyAuth
     if($code -and $auth -and $state -eq [string]$auth.state){
      try{$tok=Invoke-SpotifyToken @{grant_type='authorization_code';code=$code;redirect_uri='http://127.0.0.1:8766/spotify/callback';code_verifier=[string]$auth.verifier}
       $auth|Add-Member accessToken $tok.access_token -Force;$auth|Add-Member refreshToken $tok.refresh_token -Force
       $auth|Add-Member expiresAt (Get-Date).AddSeconds([int]$tok.expires_in).ToString('o') -Force;Save-SpotifyAuth $auth
       Send $res ([Text.Encoding]::UTF8.GetBytes('<h1>Spotify conectado al Gerry Deck</h1><p>Ya puedes cerrar esta ventana.</p>')) 'text/html; charset=utf-8'}
      catch{Send $res ([Text.Encoding]::UTF8.GetBytes('<h1>No pude conectar Spotify</h1><p>'+$_.Exception.Message+'</p>')) 'text/html; charset=utf-8'}}
     else{Send $res ([Text.Encoding]::UTF8.GetBytes('<h1>Autorización no válida</h1>')) 'text/html; charset=utf-8'}}
   '/spotify/search-play' {try{Json $res (Search-SpotifyPlay $req.QueryString['query'] $req.QueryString['kind'])}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/spotify/queue-add' {try{$q=[uri]::EscapeDataString($req.QueryString['query']);$r=Invoke-SpotifyApi 'Get' "/search?q=$q&type=track&limit=5&market=MX" $null
      if(-not $r.tracks.items.Count){Json $res @{ok=$false;error='sin_resultados'}}else{$item=$r.tracks.items[0];$dev=Get-SpotifyPcDevice
       Invoke-SpotifyApi 'Post' ("/me/player/queue?uri="+[uri]::EscapeDataString($item.uri)+"&device_id="+$dev.id) $null|Out-Null
       Json $res @{ok=$true;found=($item.name+' — '+$item.artists[0].name)}}}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/spotify/shuffle' {try{$dev=Get-SpotifyPcDevice;$on=($req.QueryString['state'] -eq 'true');Invoke-SpotifyApi 'Put' ("/me/player/shuffle?state="+$on.ToString().ToLower()+"&device_id="+$dev.id) $null|Out-Null;Json $res @{ok=$true;shuffle=$on}}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/spotify/repeat' {try{$dev=Get-SpotifyPcDevice;$mode=$req.QueryString['mode'];if($mode -notin @('track','context','off')){$mode='context'};Invoke-SpotifyApi 'Put' ("/me/player/repeat?state=$mode&device_id="+$dev.id) $null|Out-Null;Json $res @{ok=$true;repeat=$mode}}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/spotify/like' {try{$cur=Invoke-SpotifyApi 'Get' '/me/player/currently-playing?market=MX' $null;if(-not $cur.item){Json $res @{ok=$false;error='sin_cancion'}}else{Invoke-SpotifyApi 'Put' ('/me/tracks?ids='+$cur.item.id) $null|Out-Null;Json $res @{ok=$true;found=$cur.item.name}}}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/spotify/playlists' {try{$r=Invoke-SpotifyApi 'Get' '/me/playlists?limit=50' $null;Json $res @{ok=$true;playlists=@($r.items|ForEach-Object{@{name=$_.name;uri=$_.uri}})}}catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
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
   '/update' {$base='https://raw.githubusercontent.com/GerryCreative/gerry-deck/main';$v=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
     try{Invoke-WebRequest "$base/index.html?v=$v" -OutFile $panel -UseBasicParsing
       Invoke-WebRequest "$base/ajustes.html?v=$v" -OutFile (Join-Path (Split-Path -Parent $root) 'ajustes.html') -UseBasicParsing
       $html=Get-Content $panel -Raw;$ver='';if($html -match 'Gerry Deck (v[0-9.]+)'){$ver=$matches[1]}
       Json $res @{ok=$true;version=$ver;updated=$true}}
     catch{Json $res @{ok=$false;error=$_.Exception.Message}}}

   '/camera-id' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json;$id=[string]$obj.id}catch{$id=''};if($id -match '^gerry-deck-cam-[0-9a-f]{32}$'){$id|Out-File $cameraIdPath -Encoding ascii -NoNewline;Json $res @{ok=$true;id=$id}}else{Json $res @{ok=$false}}}
     elseif(Test-Path $cameraIdPath){$id=(Get-Content $cameraIdPath -Raw).Trim();Json $res @{id=$id}}else{Json $res @{id=''}}}
   '/deck-error' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();try{$obj=$body|ConvertFrom-Json}catch{$obj=@{}};Json $res (Save-DeckError $obj)}else{Json $res @{ok=$false;error='usa_post'}}}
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
# (Bambu, Spotify) ya no bloquea a las demas.
$DeckShared=[hashtable]::Synchronized(@{npBody=$null;npAt=[datetime]::MinValue})
$listener=[Net.HttpListener]::new();try{$listener.Prefixes.Add('http://+:8766/');$listener.Start()}catch{try{$listener.Close()}catch{};$listener=[Net.HttpListener]::new();$listener.Prefixes.Add('http://127.0.0.1:8766/');$listener.Start();Write-Host 'Aviso: Wi-Fi no disponible, agente solo USB. Ejecuta setup55 y acepta el permiso de Windows.' -ForegroundColor Yellow}
Write-Host 'Gerry Deck v7.7 en USB 127.0.0.1:8766 y Wi-Fi LAN con token (agente concurrente)'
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
