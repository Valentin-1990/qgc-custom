function Probe { Write-Host "--- server has: $(ffprobe -v error -rtsp_transport tcp -show_entries stream=codec_name,width -of csv=p=0 rtsp://127.0.0.1:8554/live/test)" }
if ($env:OLD_SETTINGS -eq 'true') { Click 189 116; Start-Sleep 1; Shot '2-closed' }
# Closer, as with a vehicle on the map.
[W.U]::SetCursorPos(560, 560) | Out-Null
1..8 | ForEach-Object { [W.U]::mouse_event(0x0800, 0, 0, 120, 0); Start-Sleep -m 400 }
Start-Sleep 6; Shot '3-zoomed'
Click 649 223; Start-Sleep 6
Click 145 116; Start-Sleep 1; Shot '4-full-listening'
# On the air, then from one camera to the other: the stream must not notice.
Click 583 113; Start-Sleep 12; Probe
Click 290 418; Start-Sleep 3; Click 145 116; Start-Sleep 1; Shot '5-other-full-on-air'
Click 189 116; Start-Sleep 8; Probe; Shot '6-windows-on-air'
