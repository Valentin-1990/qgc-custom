function Stamp($what) { Write-Host "STEP $((Get-Date).ToString('HH:mm:ss.fff')) $what" }
function Files { Get-ChildItem "$env:USERPROFILE\Documents" -Recurse -Include *.mkv,*.mp4,*.mov | ForEach-Object { Write-Host "FILE $($_.Name) $($_.Length) $(ffprobe -v error -show_entries stream=codec_name,width:format=duration -of csv=p=0 $_.FullName)" } }
Start-Sleep 5
Stamp 'record both'; Click 581 223; Click 223 418; Start-Sleep 8; Shot '2-recording'
Stamp 'front fills the view'; Click 649 223; Start-Sleep 4; Shot '3-full-recording'
Stamp 'front stops'; Click 148 116; Start-Sleep 3; Shot '4-front-stopped'
Stamp 'a camera that goes away'; Get-Process ffmpeg | Stop-Process -Force; Start-Sleep 12; Shot '5-lost'
foreach ($cam in @(@('front','testsrc2','1280x720'), @('back','smptebars','640x480'))) {
    Start-Process ffmpeg "-v error -re -f lavfi -i $($cam[1])=size=$($cam[2]):rate=25 -f lavfi -i sine=frequency=440 -c:v libx264 -preset ultrafast -tune zerolatency -g 25 -pix_fmt yuv420p -c:a pcm_alaw -ar 8000 -ac 1 -f rtsp rtsp://127.0.0.1:8554/$($cam[0])" -WindowStyle Hidden
}
Start-Sleep 30; Shot '6-back-again'
Stamp 'back stops'; Click 223 418; Start-Sleep 3; Shot '7-all-stopped'
Files
