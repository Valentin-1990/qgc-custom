function Probe { Write-Host "--- server has: $(ffprobe -v error -rtsp_transport tcp -show_entries stream=codec_name,width -of csv=p=0 rtsp://127.0.0.1:8554/live/test)" }
if ($env:OLD_SETTINGS -ne 'true') { Click 649 223 }
Start-Sleep 2; Shot '2-front-full'
# From one full camera straight to the other.
Click 290 418; Start-Sleep 2; Shot '3-back-full'
# A click on the small map.
Click 130 660; Start-Sleep 2; Shot '4-map'
DoubleClick 500 330; Start-Sleep 1; Shot '5-double-click'
DoubleClick 600 550; Start-Sleep 1; Shot '6-double-click-back'
