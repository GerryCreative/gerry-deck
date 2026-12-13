# Gerry Deck Agent — solo 127.0.0.1, whitelist, sin puertos publicos
$ErrorActionPreference='SilentlyContinue'
$root=Split-Path -Parent $MyInvocation.MyCommand.Path
$panel=Join-Path (Split-Path -Parent $root) 'index.html'
$configPath=Join-Path $root 'config.json'
$photoFolder=Join-Path $env:USERPROFILE 'Documents\phone box'
if(Test-Path $configPath){try{$c=Get-Content $configPath -Raw|ConvertFrom-Json;if($c.photoFolder){$photoFolder=$c.photoFolder}}catch{}}
$listener=[Net.HttpListener]::new();$listener.Prefixes.Add('http://127.0.0.1:8766/');$listener.Start()
Write-Host 'Gerry Deck en http://127.0.0.1:8766/'
function Send($res,$bytes,$type){$res.ContentType=$type;$res.Headers.Add('Cache-Control','no-store');$res.OutputStream.Write($bytes,0,$bytes.Length);$res.Close()}
function Json($res,$obj){Send $res ([Text.Encoding]::UTF8.GetBytes(($obj|ConvertTo-Json -Depth 6))) 'application/json'}
while($listener.IsListening){
 $ctx=$listener.GetContext();$req=$ctx.Request;$res=$ctx.Response;$path=$req.Url.AbsolutePath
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
   '/control' {switch($req.QueryString['action']){
      'lock'{rundll32.exe user32.dll,LockWorkStation}
      'screen_off'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);' -Name W -PassThru)::SendMessage(-1,0x0112,0xF170,2)}
      'screen_on'{(Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W2 -PassThru)::SendMessage(-1,0x0112,0xF170,-1);(Add-Type '[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);' -Name W3 -PassThru)::mouse_event(1,1,1,0,0)}
      'mute'{$w=New-Object -ComObject WScript.Shell;$w.SendKeys([char]173)}
      'shutdown'{shutdown.exe /s /t 5}'restart'{shutdown.exe /r /t 5}}
     Json $res @{ok=$true}}
   '/volume' {$level=[int]$req.QueryString['level'];$w=New-Object -ComObject WScript.Shell
     1..50|ForEach-Object{$w.SendKeys([char]174)};1..[math]::Round($level/2)|ForEach-Object{$w.SendKeys([char]175)};Json $res @{ok=$true;level=$level}}
   '/spotify' {$a=$req.QueryString['action'];$q=$req.QueryString['query']
     # Teclas multimedia reales Windows (VK_MEDIA_*) + app Spotify, nunca navegador
     if(-not ([System.Management.Automation.PSTypeName]'MediaKey').Type){
       Add-Type '[DllImport("user32.dll")]public static extern void keybd_event(byte bVk,byte bScan,uint dwFlags,UIntPtr dwExtraInfo);' -Name MediaKey -Namespace Win32}
     function Send-MediaKey($vk){[Win32.MediaKey]::keybd_event($vk,0,0,[UIntPtr]::Zero);Start-Sleep -Milliseconds 60;[Win32.MediaKey]::keybd_event($vk,0,2,[UIntPtr]::Zero)}

     function Open-SpotifyUri($uri){
       $exe=Join-Path $env:APPDATA 'Spotify\Spotify.exe'
       if(Test-Path $exe){Start-Process $exe -ArgumentList "--uri=$uri";return 'spotify-exe'}
       Start-Process $uri;return 'protocol'}
     $spError='';$spHow=''
     switch($a){
      'play'{Send-MediaKey 0xB3}
      'pause'{Send-MediaKey 0xB3}
      'next'{Send-MediaKey 0xB0}
      'prev'{Send-MediaKey 0xB1}
      'stop'{Send-MediaKey 0xB2}
      'open'{try{$spHow=Open-SpotifyUri 'spotify:'}catch{$spError=$_.Exception.Message}}
      'search'{if($q){try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString($q))}catch{$spError=$_.Exception.Message}}}
      'play_uri'{$title=$req.QueryString['title'];$artist=$req.QueryString['artist']
       if($q -match '^spotify:track:[A-Za-z0-9]{22}$'){
         try{$spHow=Open-SpotifyUri $q}catch{$spError=$_.Exception.Message
           try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString("$title $artist"))}catch{$spError=$_.Exception.Message}}}
       elseif($title){try{$spHow=Open-SpotifyUri ("spotify:search:"+[uri]::EscapeDataString("$title $artist"))}catch{$spError=$_.Exception.Message}}
       else{$spError='uri_invalida'}}
      default{Start-Process 'spotify:'}}
     Json $res @{ok=($spError -eq '');action=$a;target='spotify-app-pc';how=$spHow;error=$spError}}
   '/now-playing' {$body=@{title='';artist='';album='';status='';playing=$false;source='';cover='';position=0;duration=0;sessions=0;error=''}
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
     Json $res $body}
   '/speak' {$text=$req.QueryString['text'];if($text){Start-Process powershell -WindowStyle Hidden -ArgumentList '-Command',("Add-Type -AssemblyName System.Speech;`$v=New-Object System.Speech.Synthesis.SpeechSynthesizer;`$v.Rate=0;`$v.Speak([uri]::UnescapeDataString('"+[uri]::EscapeDataString($text)+"'))")};Json $res @{ok=$true}}
   '/update' {$base='https://raw.githubusercontent.com/GerryCreative/gerry-deck/main';$v=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
     try{Invoke-WebRequest "$base/index.html?v=$v" -OutFile $panel -UseBasicParsing
       Invoke-WebRequest "$base/ajustes.html?v=$v" -OutFile (Join-Path (Split-Path -Parent $root) 'ajustes.html') -UseBasicParsing
       $html=Get-Content $panel -Raw;$ver='';if($html -match 'Gerry Deck (v[0-9.]+)'){$ver=$matches[1]}
       Json $res @{ok=$true;version=$ver;updated=$true}}
     catch{Json $res @{ok=$false;error=$_.Exception.Message}}}
   '/config' {if($req.HttpMethod -eq 'POST'){$reader=New-Object IO.StreamReader($req.InputStream);$body=$reader.ReadToEnd();
      try{$obj=$body|ConvertFrom-Json;if(-not $obj.version){$obj|Add-Member -NotePropertyName version -NotePropertyValue ([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) -Force}
      $obj|Add-Member -NotePropertyName updatedAt -NotePropertyValue (Get-Date).ToString('o') -Force
      $body=$obj|ConvertTo-Json -Depth 8}catch{}
      $body|Out-File $configPath -Encoding utf8;Json $res @{ok=$true;version=$obj.version}}
     elseif(Test-Path $configPath){Send $res ([IO.File]::ReadAllBytes($configPath)) 'application/json'}else{Json $res @{}}}
   default {$res.StatusCode=404;$res.Close()}
  }
 }catch{$res.StatusCode=500;$res.Close()}
}
