# Runs the installed QGroundControl with two RTSP test cameras and a local RTMP server, and takes screenshots.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace W -Name U -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, System.IntPtr e);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
'@
[W.U]::SetProcessDPIAware() | Out-Null
$out = "$PWD\shots"; New-Item -ItemType Directory -Force $out | Out-Null
function Shot($name) {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $bmp.Save("$out\$name.png")
    $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
    $quality = New-Object System.Drawing.Imaging.EncoderParameters 1
    $quality.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 70L
    $mem = New-Object System.IO.MemoryStream
    $bmp.Save($mem, $codec, $quality)
    # In the log too, for reading without the artifact.
    $text = [Convert]::ToBase64String($mem.ToArray())
    Write-Host "shot $name $($b.Width)x$($b.Height)"
    for ($i = 0; $i -lt $text.Length; $i += 2000) { Write-Host "IMG:${name}:$($text.Substring($i, [Math]::Min(2000, $text.Length - $i)))" }
}
function Click($x, $y) { [W.U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -m 300; [W.U]::mouse_event(2,0,0,0,0); Start-Sleep -m 100; [W.U]::mouse_event(4,0,0,0,0); Start-Sleep -m 700 }
function DoubleClick($x, $y) { [W.U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -m 300; 1..2 | ForEach-Object { [W.U]::mouse_event(2,0,0,0,0); Start-Sleep -m 30; [W.U]::mouse_event(4,0,0,0,0); Start-Sleep -m 60 }; Start-Sleep -m 900 }
function Drag($x, $y, $x2, $y2) {
    [W.U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -m 300; [W.U]::mouse_event(2,0,0,0,0)
    1..20 | ForEach-Object { [W.U]::SetCursorPos($x + ($x2-$x)*$_/20, $y + ($y2-$y)*$_/20) | Out-Null; Start-Sleep -m 30 }
    [W.U]::mouse_event(4,0,0,0,0); Start-Sleep -m 700
}

@"
hls: no
webrtc: no
srt: no
moq: no
paths:
  all_others:
"@ | Set-Content -Encoding ascii mediamtx.yml
Start-Process .\mediamtx.exe mediamtx.yml -RedirectStandardOutput server.log -WindowStyle Hidden
Start-Sleep 2
foreach ($cam in @(@('front','testsrc2','1280x720'), @('back','smptebars','640x480'))) {
    Start-Process ffmpeg "-v error -re -f lavfi -i $($cam[1])=size=$($cam[2]):rate=25 -f lavfi -i sine=frequency=440 -c:v libx264 -preset ultrafast -tune zerolatency -g 25 -pix_fmt yuv420p -c:a pcm_alaw -ar 8000 -ac 1 -f rtsp rtsp://127.0.0.1:8554/$($cam[0])" -WindowStyle Hidden
}

$exe = (Get-ChildItem "$env:ProgramFiles" -Recurse -Filter QGroundControl*.exe -ErrorAction SilentlyContinue | Where-Object Name -notmatch 'nstall' | Select-Object -First 1).FullName
Write-Host "exe $exe"
$p = Start-Process $exe -PassThru; Start-Sleep 12; Stop-Process -Id $p.Id -Force; Start-Sleep 1
$ini = (Get-ChildItem $env:APPDATA -Recurse -Filter 'QGroundControl*.ini' | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
Write-Host "ini $ini"
$cams = '[{"id":"aaaaaaaa1","name":"Front","enabled":true,"mainUrl":"rtsp://user:secret@127.0.0.1:8554/front","subUrl":"","tcp":true,"audio":true,"geometry":[0.35,0.2,0.3,0.35]},{"id":"bbbbbbbb2","name":"Back","enabled":true,"mainUrl":"rtsp://127.0.0.1:8554/back","subUrl":"","tcp":true,"audio":true,"geometry":[0.05,0.5,0.25,0.3]}]'
$text = Get-Content $ini -Raw
if ($text -match 'firstRunPromptIdsShown=') { $text = $text -replace 'firstRunPromptIdsShown=.*', 'firstRunPromptIdsShown="1,2,3,4,5"' } else { $text = $text -replace '\[General\]', "[General]`r`nfirstRunPromptIdsShown=`"1,2,3,4,5`"" }
$text += "`r`n[VideoCameraList]`r`ncameras=`"" + $cams.Replace('"','\"') + "`"`r`nstreamUrl=rtmp://127.0.0.1:1935/live/test`r`n"
# The test machine has no graphics card.
$video = "forceVideoDecoder=1`r`nforceCpuVideoPath=true"
if ($env:OLD_SETTINGS -eq 'true') {
    # As the first version left them: its full-size camera was the video source.
    $video += "`r`nvideoSource=RTSP Video Stream`r`nrtspUrl=rtspt://user:secret@127.0.0.1:8554/front"
}
if ($text -match '\[Video\]') { $text = $text -replace '\[Video\]', "[Video]`r`n$video" } else { $text += "`r`n[Video]`r`n$video`r`n" }
$buttons = '[{"label":"Lights","color":"#2e7d32","channel":9,"onValue":1900,"offValue":1100,"momentary":false},{"label":"Horn","color":"#ef6c00","channel":10,"onValue":1900,"offValue":1100,"momentary":true},{"label":"Lights low","color":"#fdd835","channel":9,"onValue":1500,"offValue":1100,"momentary":false}]'
$text += "`r`n[RcButtonList]`r`nbuttons=`"" + $buttons.Replace('"','\"') + "`"`r`ncolumns=3`r`n"
[IO.File]::WriteAllText($ini, $text)

# A simulated ArduPilot rover, and a second link to it that logs what its channels are.
New-Item -ItemType Directory -Force sitl | Out-Null
$base = 'https://firmware.ardupilot.org/Tools/MissionPlanner/sitl'
$page = (Invoke-WebRequest "$base/" -UseBasicParsing).Content
$files = [regex]::Matches($page, '([\w.+-]+\.(dll|elf|exe))\b') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
Write-Host "sitl files: $files"
$files | Where-Object { $_ -match '^cyg.*\.dll$|^ArduRover' } | ForEach-Object { Invoke-WebRequest "$base/$_" -OutFile "sitl\$_" }
$rover = Get-ChildItem sitl -Filter *Rover* | Select-Object -First 1
Copy-Item $rover.FullName sitl\rover.exe
Invoke-WebRequest https://raw.githubusercontent.com/ArduPilot/ardupilot/master/Tools/autotest/default_params/rover.parm -OutFile sitl\rover.parm
Start-Process "$PWD\sitl\rover.exe" '-M rover --home 50.45,30.52,100,0 --defaults rover.parm --serial0 udpclient:127.0.0.1:14550 -I0' -WorkingDirectory "$PWD\sitl" -RedirectStandardOutput sitl.log -RedirectStandardError sitl-err.log -WindowStyle Hidden
Start-Sleep 5
pip install -q pymavlink
Start-Process python "$PWD\tests\rc_log.py" -RedirectStandardOutput rc.log -RedirectStandardError rc-err.log -WindowStyle Hidden

$p = Start-Process $exe -ArgumentList '--logging:Video.VideoManager,Video.GStreamer,Video.VideoCameraList,Video.RtmpRestreamer,Video.VideoStreamController' -PassThru -RedirectStandardError err.log -RedirectStandardOutput qgc.log
Start-Sleep 25
[W.U]::ShowWindow($p.MainWindowHandle, 3) | Out-Null; [W.U]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
Start-Sleep 3
Shot '1-start'
. .\steps.ps1
Write-Host '--- server'; Get-Content server.log -Tail 40
Write-Host '--- rc'; Get-Content rc.log, rc-err.log, sitl.log, sitl-err.log -ErrorAction SilentlyContinue | Select-Object -First 80
Write-Host '--- qgc'; Get-Content qgc.log, err.log -ErrorAction SilentlyContinue | Select-Object -First 170
Write-Host "--- ini"; (Get-Content $ini | Select-String 'geometry|streamUrl|rtspUrl|videoSource').Line
Write-Host "alive: $(-not $p.HasExited)"
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
Exit 0
