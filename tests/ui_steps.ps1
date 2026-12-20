function Zoom($n) { [W.U]::SetCursorPos(700, 650) | Out-Null; 1..$n | ForEach-Object { [W.U]::mouse_event(0x0800, 0, 0, 120, 0); Start-Sleep -m 300 }; Start-Sleep 5 }
if ($env:OLD_SETTINGS -eq 'true') {
    Shot '2-first'
    Click 130 660; Start-Sleep 3; Shot '3-swapped'
    Click 130 660; Start-Sleep 5; Shot '4-swapped-back'
    Click 130 660; Start-Sleep 3; Zoom 30; Shot '5-near'
    Click 130 660; Start-Sleep 6; Shot '6-near-small'
} else {
    Zoom 30; Shot '5-near'
    Click 649 223; Start-Sleep 6; Shot '6-near-small'
}
