# The first window's full-size button: the camera becomes the main picture.
Click 649 223; Start-Sleep 8; Shot '2-main'
# On the air.
Click 583 113; Start-Sleep 12; Shot '3-on'
$probe = ffprobe -v error -rtsp_transport tcp -show_entries stream=codec_name,width -of csv=p=0 rtsp://127.0.0.1:8554/live/test
Write-Host "--- server has: $probe"
# The other window: dragged, resized, listened to.
Drag 150 500 500 400
Shot '4-dragged'
Click 26 50; Start-Sleep 2; Shot '5-menu'
Click 65 241; Start-Sleep 3; Shot '6-settings'
