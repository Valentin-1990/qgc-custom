Click 649 223; Start-Sleep 8; Shot '2-main'
Click 583 113; Start-Sleep 12; Shot '3-on'
function Probe { Write-Host "--- server has: $(ffprobe -v error -rtsp_transport tcp -show_entries stream=codec_name,width -of csv=p=0 rtsp://127.0.0.1:8554/live/test)" }
Probe
# The other window: dragged, resized, listened to.
Drag 150 500 500 400
Drag 650 490 760 600
Click 712 318; Shot '4-window'
# The stream with sound.
Click 712 113; Start-Sleep 15; Probe; Shot '5-sound'
Click 623 113; Start-Sleep 2; Shot '6-off'
Click 26 50; Start-Sleep 2; Click 65 241; Start-Sleep 12; Shot '7-settings'
