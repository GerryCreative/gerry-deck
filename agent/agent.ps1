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
     switch($a){
      'play'{Send-MediaKey 0xB3}
      'pause'{Send-MediaKey 0xB3}
      'next'{Send-MediaKey 0xB0}
      'prev'{Send-MediaKey 0xB1}
      'stop'{Send-MediaKey 0xB2}
      'open'{Start-Process 'spotify:'}
      'search'{if($q){Start-Process ("spotify:search:"+[uri]::EscapeDataString($q))}}
      'play_uri'{if($q){Start-Process ("spotify:search:"+[uri]::EscapeDataString($q))}}
      default{Start-Process 'spotify:'}}
     Json $res @{ok=$true;action=$a;target='spotify-app-pc'}}
   '/now-playing' {$body=@{title='';artist='';album='';status='';source='';cover=''}
     try{Add-Type -AssemblyName System.Runtime.WindowsRuntime
      $mgr=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]::RequestAsync().GetAwaiter().GetResult()
      $sessions=$mgr.GetSessions();$s=$null
      foreach($cand in $sessions){if($cand.SourceAppUserModelId -match 'spotify'){$s=$cand;break}}
      if(-not $s){$s=$mgr.GetCurrentSession()}
      if($s){$p=$s.TryGetMediaPropertiesAsync().GetAwaiter().GetResult();$info=$s.GetPlaybackInfo()
        $cover=''
        $coverKey="$($p.Title)|$($p.Artist)"
        if($script:coverKey -eq $coverKey -and $script:coverData){$cover=$script:coverData}
        elseif($p.Thumbnail){try{
          $stream=$p.Thumbnail.OpenReadAsync().GetAwaiter().GetResult()
          $netStream=[System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream)
          $ms=New-Object System.IO.MemoryStream
          $netStream.CopyTo($ms)
          $mime=$stream.ContentType;if(-not $mime){$mime='image/jpeg'}
          $cover='data:'+$mime+';base64,'+[Convert]::ToBase64String($ms.ToArray())
          $script:coverKey=$coverKey;$script:coverData=$cover
        }catch{$cover=''}}
        $body=@{title=$p.Title;artist=$p.Artist;album=$p.AlbumTitle;status=[string]$info.PlaybackStatus;source=[string]$s.SourceAppUserModelId;cover=$cover}}}catch{}
     Json $res $body}
   '/speak' {$text=$req.QueryString['text'];if($text){Start-Process powershell -WindowStyle Hidden -ArgumentList '-Command',("Add-Type -AssemblyName System.Speech;`$v=New-Object System.Speech.Synthesis.SpeechSynthesizer;`$v.Rate=0;`$v.Speak([uri]::UnescapeDataString('"+[uri]::EscapeDataString($text)+"'))")};Json $res @{ok=$true}}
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
