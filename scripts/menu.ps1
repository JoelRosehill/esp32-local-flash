. (Join-Path $PSScriptRoot 'common.ps1')

$Host.UI.RawUI.WindowTitle = 'ESP32 Local Flash'

function Show-Menu {
    Clear-Host
    Write-Host ''
    Write-Host '   ESP32 LOCAL FLASH' -ForegroundColor Cyan
    Write-Host '   Portable, offline, no admin rights needed.' -ForegroundColor DarkGray
    Write-Host ("   $Script:Root") -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '   1  Flash firmware' -ForegroundColor White
    Write-Host '   2  Flash firmware (erase the chip first)'
    Write-Host '   3  Serial monitor  (watch the board output)'
    Write-Host ''
    Write-Host '   4  Board info  (chip, MAC, flash size)'
    Write-Host '   5  List serial ports'
    Write-Host '   6  Flash firmware slowly  (115200 baud - use if flashing fails)'
    Write-Host '   7  Erase the whole chip'
    Write-Host '   8  Back up the current flash contents'
    Write-Host ''
    Write-Host '   B  Build firmware from projects\  (compiles offline)'
    Write-Host '   9  Open this folder in Explorer'
    Write-Host '   0  Exit'
    Write-Host ''
}

while ($true) {
    Show-Menu
    $choice = Read-Host '   Choice'
    try {
        switch ($choice.Trim()) {
            '1' { & (Join-Path $PSScriptRoot 'flash.ps1') }
            '2' { & (Join-Path $PSScriptRoot 'flash.ps1') -EraseFirst }
            '3' { & (Join-Path $PSScriptRoot 'monitor.ps1') }
            '4' { & (Join-Path $PSScriptRoot 'tools.ps1') -Action info }
            '5' { & (Join-Path $PSScriptRoot 'tools.ps1') -Action ports }
            '6' { & (Join-Path $PSScriptRoot 'flash.ps1') -Baud 115200 }
            '7' { & (Join-Path $PSScriptRoot 'tools.ps1') -Action erase }
            '8' { & (Join-Path $PSScriptRoot 'tools.ps1') -Action backup }
            'b' { & (Join-Path $PSScriptRoot 'build.ps1') }
            '9' { Start-Process explorer.exe $Script:Root }
            '0' { return }
            'q' { return }
            default { }
        }
    } catch {
        Write-Host ''
        Write-Err $_.Exception.Message
        Pause-Here
    }
}
