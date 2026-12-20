function Stamp($what) { Write-Host "STEP $((Get-Date).ToString('HH:mm:ss.fff')) $what" }
Start-Sleep 20
Stamp 'lights on'; Click 382 619; Start-Sleep 1; Shot '2-lights'; Start-Sleep 5
Stamp 'lights low instead'; Click 602 619; Start-Sleep 1; Shot '3-low'
Stamp 'lights low off'; Click 602 619; Start-Sleep 5
Stamp 'horn held 1.5 s'
[W.U]::SetCursorPos(492, 619) | Out-Null; Start-Sleep -m 300
[W.U]::mouse_event(2,0,0,0,0); Start-Sleep -m 1200; Shot '4-horn'; Start-Sleep -m 300; [W.U]::mouse_event(4,0,0,0,0)
Stamp 'horn released'; Start-Sleep 5; Shot '5-all-off'
Click 26 50; Start-Sleep 2; Click 65 241; Start-Sleep 8; Shot '6-settings'
