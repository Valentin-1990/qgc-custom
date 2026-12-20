function Stamp($what) { Write-Host "STEP $((Get-Date).ToString('HH:mm:ss.fff')) $what" }
Start-Sleep 20
Stamp 'lights on'; Click 382 619; Start-Sleep 1; Shot '2-lights'
Stamp 'lights low instead'; Click 602 619; Start-Sleep 1
Stamp 'lights low off'; Click 602 619; Start-Sleep 5
Stamp 'horn held 1.5 s'
[W.U]::SetCursorPos(492, 619) | Out-Null; Start-Sleep -m 300
[W.U]::mouse_event(2,0,0,0,0); Start-Sleep -m 1500; [W.U]::mouse_event(4,0,0,0,0)
Stamp 'horn released'; Start-Sleep 5
Click 26 50; Start-Sleep 2; Click 65 241; Start-Sleep 8; Click 75 201; Start-Sleep 3; Shot '3-settings'
[W.U]::SetCursorPos(600, 600) | Out-Null
1..40 | ForEach-Object { [W.U]::mouse_event(0x0800, 0, 0, [uint32]([uint32]::MaxValue - 119), 0); Start-Sleep -m 60 }
Start-Sleep 2; Shot '4-settings-end'
Click 26 50; Start-Sleep 3; Shot '5-back'
Stamp 'lights on, then the vehicle is gone'; Click 382 619; Start-Sleep 2
Stop-Process -Name rover -Force; Start-Sleep 9; Shot '6-no-link'
