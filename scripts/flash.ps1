param([string]$Port, [string]$Set, [switch]$EraseFirst, [string]$Baud)

. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'firmware.ps1')

Write-Head 'Flash firmware'
Assert-Tooling

# ---- pick the firmware set -------------------------------------------------
$sets = @(Get-FirmwareSets)
if ($sets.Count -eq 0) {
    Write-Err 'No firmware found.'
    Write-Info "Put your .bin file(s) in:  $Script:FirmwareDir"
    Write-Info 'See firmware\README.txt for the expected layout.'
    Pause-Here; return
}

$chosen = $null
if ($Set) { $chosen = $sets | Where-Object { $_.Name -eq $Set } | Select-Object -First 1 }

if (-not $chosen) {
    if ($sets.Count -eq 1) {
        $chosen = $sets[0]
        Write-Ok "Firmware: $($chosen.Name)"
    } else {
        Write-Host ''
        Write-Host '  Firmware available:' -ForegroundColor White
        for ($i = 0; $i -lt $sets.Count; $i++) {
            Write-Host ("   {0,2}) {1}" -f ($i + 1), $sets[$i].Name)
            foreach ($b in $sets[$i].Bins) {
                Write-Host ("        - {0}  ({1:N0} bytes)" -f $b.Name, $b.Length) -ForegroundColor DarkGray
            }
        }
        $ans = Read-Host '  Choose firmware by number'
        if (-not ($ans -match '^\d+$') -or [int]$ans -lt 1 -or [int]$ans -gt $sets.Count) {
            Write-Err 'Invalid choice.'; Pause-Here; return
        }
        $chosen = $sets[[int]$ans - 1]
    }
}

# ---- pick the port ---------------------------------------------------------
if (-not $Port) { $Port = Select-ComPort }
if (-not $Port) { Pause-Here; return }

# ---- identify the chip -----------------------------------------------------
$chip = Get-ChipType -Port $Port
if (-not $chip) {
    Write-Warn2 'The board did not answer.'
    Write-Info 'If your board has BOOT and EN/RST buttons: hold BOOT, tap EN/RST, release BOOT,'
    Write-Info 'then try again. See TROUBLESHOOTING.md for the rest.'
    Pause-Here; return
}

# ---- build the plan --------------------------------------------------------
try {
    $plan = Resolve-FlashPlan -Set $chosen -Chip $chip
} catch {
    Write-Err $_.Exception.Message
    Pause-Here; return
}

$useBaud = '460800'
if ($plan.Baud) { $useBaud = $plan.Baud }
if ($Baud)      { $useBaud = $Baud }

Write-Host ''
Write-Host '  Flash plan' -ForegroundColor White
Write-Info "source    : $($plan.Source)"
Write-Info "chip      : $($plan.Chip)"
Write-Info "port      : $Port"
Write-Info "baud      : $useBaud"
foreach ($p in $plan.Parts) {
    Write-Host ("        {0,-9} {1}" -f $p[0], (Split-Path -Leaf $p[1])) -ForegroundColor White
}

Write-Host ''
$go = Read-Host '  Flash now? [Y/n]'
if ($go -and $go.ToLower().StartsWith('n')) { Write-Info 'Cancelled.'; Pause-Here; return }

# ---- optional erase --------------------------------------------------------
if ($EraseFirst) {
    $code = Invoke-EspTool -LogName 'erase' -Arguments @(
        '--chip', $plan.Chip, '--port', $Port, '--baud', $useBaud, 'erase-flash')
    if ($code -ne 0) { Write-Err 'Erase failed - stopping.'; Pause-Here; return }
}

# ---- flash -----------------------------------------------------------------
$argv = @('--chip', $plan.Chip, '--port', $Port, '--baud', $useBaud, '--after', 'hard-reset', 'write-flash')

$fs = '--flash-size'; $fsv = 'detect'
if ($plan.FlashSize) { $fsv = $plan.FlashSize }
$argv += @($fs, $fsv)
if ($plan.FlashMode) { $argv += @('--flash-mode', $plan.FlashMode) }
if ($plan.FlashFreq) { $argv += @('--flash-freq', $plan.FlashFreq) }

foreach ($p in $plan.Parts) { $argv += @($p[0], $p[1]) }

$code = Invoke-EspTool -LogName 'flash' -Arguments $argv

Write-Host ''
if ($code -eq 0) {
    Write-Ok 'Flashed successfully. The board has been reset and is running the new firmware.'
    Write-Info 'Use option 3 in the menu to watch its serial output.'
} else {
    Write-Err "Flashing failed (exit code $code)."
    Write-Info 'Read the error above, then see TROUBLESHOOTING.md.'
    Write-Info 'A lower baud rate often helps: menu option 6.'
}
Pause-Here
