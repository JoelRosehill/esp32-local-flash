param([string]$Port, [int]$BaudRate = 115200)

. (Join-Path $PSScriptRoot 'common.ps1')

Write-Head 'Serial monitor'

if (-not $Port) { $Port = Select-ComPort }
if (-not $Port) { Pause-Here; return }

$ans = Read-Host "  Baud rate [$BaudRate]"
if ($ans -match '^\d+$') { $BaudRate = [int]$ans }

$sp = New-Object System.IO.Ports.SerialPort $Port, $BaudRate, 'None', 8, 'One'
$sp.ReadTimeout  = 100
$sp.WriteTimeout = 500
# Idle state for ESP32 auto-reset circuits: both lines de-asserted.
$sp.DtrEnable = $false
$sp.RtsEnable = $false

try { $sp.Open() }
catch {
    Write-Err "Could not open $Port : $($_.Exception.Message)"
    Write-Info 'Another program (Arduino IDE, PuTTY, another monitor window) may be holding the port.'
    Pause-Here; return
}

Write-Ok "Connected to $Port at $BaudRate baud."
Write-Info 'Typing is sent to the board.  Ctrl+R = reset board   Esc = quit'
Write-Host ('-' * 62) -ForegroundColor DarkGray

try {
    while ($true) {
        if ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Escape') { break }
            if ($k.Key -eq 'R' -and $k.Modifiers -band [ConsoleModifiers]::Control) {
                # Pulse EN/RST through RTS, as the USB-serial auto-reset circuit does.
                $sp.RtsEnable = $true; Start-Sleep -Milliseconds 120; $sp.RtsEnable = $false
                Write-Host ''
                Write-Host '  --- board reset ---' -ForegroundColor DarkCyan
                continue
            }
            if ($k.Key -eq 'Enter') { $sp.Write("`r`n") }
            elseif ($k.KeyChar) { $sp.Write([string]$k.KeyChar) }
        }

        try {
            $data = $sp.ReadExisting()
            if ($data) { Write-Host -NoNewline $data }
        } catch [TimeoutException] { }

        Start-Sleep -Milliseconds 20
    }
} finally {
    if ($sp.IsOpen) { $sp.Close() }
    $sp.Dispose()
    Write-Host ''
    Write-Host ('-' * 62) -ForegroundColor DarkGray
    Write-Ok 'Monitor closed, port released.'
}
Pause-Here
