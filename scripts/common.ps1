# Shared helpers for the ESP32 Local Flash environment.
# Pure Windows PowerShell 5.1 - no admin rights, no installs, no network.

$ErrorActionPreference = 'Stop'

$Script:Root        = Split-Path -Parent $PSScriptRoot
$Script:EspTool     = Join-Path $Script:Root 'tools\esptool.exe'
$Script:FirmwareDir = Join-Path $Script:Root 'firmware'
$Script:LogDir      = Join-Path $Script:Root 'logs'

function Write-Head([string]$Text) {
    Write-Host ''
    Write-Host ('=' * 62) -ForegroundColor DarkCyan
    Write-Host ("  $Text") -ForegroundColor Cyan
    Write-Host ('=' * 62) -ForegroundColor DarkCyan
}

function Write-Ok([string]$t)   { Write-Host "  [OK]  $t"   -ForegroundColor Green }
function Write-Warn2([string]$t){ Write-Host "  [!]   $t"   -ForegroundColor Yellow }
function Write-Err([string]$t)  { Write-Host "  [X]   $t"   -ForegroundColor Red }
function Write-Info([string]$t) { Write-Host "        $t"   -ForegroundColor Gray }

function Assert-Tooling {
    if (-not (Test-Path $Script:EspTool)) {
        Write-Err "esptool.exe is missing."
        Write-Info "Expected at: $Script:EspTool"
        Write-Info "Copy the whole folder again - the tools\ directory must come with it."
        throw 'esptool.exe not found'
    }
}

# ---------------------------------------------------------------- serial ports

function Get-ComPorts {
    $found = @{}

    # Friendly names via PnP (works without admin).
    try {
        $devs = Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop |
                Where-Object { $_.Name -match '\((COM\d+)\)' }
        foreach ($d in $devs) {
            if ($d.Name -match '\((COM\d+)\)') {
                $p = $Matches[1]
                $found[$p] = ($d.Name -replace '\s*\(COM\d+\)\s*$', '')
            }
        }
    } catch { }

    # Fallback / union: raw port names.
    try {
        foreach ($p in [System.IO.Ports.SerialPort]::GetPortNames()) {
            $p = $p.Trim()
            if ($p -and -not $found.ContainsKey($p)) { $found[$p] = 'Serial port' }
        }
    } catch { }

    $found.GetEnumerator() |
        ForEach-Object {
            [pscustomobject]@{
                Port    = $_.Key
                Name    = $_.Value
                Number  = [int]($_.Key -replace '\D', '')
                Likely  = ($_.Value -match 'CP210|CH34|CH9102|FTDI|FT232|Silicon Labs|USB Serial|USB-SERIAL|USB JTAG|Espressif|USB Single Serial')
            }
        } | Sort-Object Number
}

function Select-ComPort {
    $ports = @(Get-ComPorts)

    if ($ports.Count -eq 0) {
        Write-Err 'No COM ports found.'
        Write-Info 'Plug the board in with a DATA USB cable (charge-only cables will not work),'
        Write-Info 'then see TROUBLESHOOTING.md - the USB-serial driver may be missing.'
        return $null
    }

    $auto = @($ports | Where-Object { $_.Likely })
    if ($ports.Count -eq 1) {
        Write-Ok "Using $($ports[0].Port)  -  $($ports[0].Name)"
        return $ports[0].Port
    }
    if ($auto.Count -eq 1) {
        Write-Ok "Auto-selected $($auto[0].Port)  -  $($auto[0].Name)"
        Write-Info 'Press Enter to accept, or type another COM number.'
        $ans = Read-Host '  Port (Enter = accept)'
        if ([string]::IsNullOrWhiteSpace($ans)) { return $auto[0].Port }
        if ($ans -match '^\d+$') { return "COM$ans" }
        return $ans.ToUpper()
    }

    Write-Host ''
    Write-Host '  Available serial ports:' -ForegroundColor White
    for ($i = 0; $i -lt $ports.Count; $i++) {
        $tag = '   '
        if ($ports[$i].Likely) { $tag = ' * ' }
        Write-Host ("   {0,2}){1}{2,-7} {3}" -f ($i + 1), $tag, $ports[$i].Port, $ports[$i].Name)
    }
    Write-Info '(* = looks like a USB-serial adapter)'
    $ans = Read-Host '  Choose a port by number'
    if ($ans -match '^\d+$' -and [int]$ans -ge 1 -and [int]$ans -le $ports.Count) {
        return $ports[[int]$ans - 1].Port
    }
    Write-Err 'Invalid choice.'
    return $null
}

# -------------------------------------------------------------------- esptool

# esptool writes to stderr; PowerShell wraps those lines in ErrorRecords whose
# ToString() is often just the exception type. Recover the original text.
function ConvertTo-NativeLine($Item) {
    if ($Item -is [System.Management.Automation.ErrorRecord]) {
        if ($Item.TargetObject -is [string] -and $Item.TargetObject) { return $Item.TargetObject }
        $m = $Item.Exception.Message
        if ($m -and $m -notmatch '^System\.Management\.Automation\.') { return $m }
        return ''
    }
    return [string]$Item
}

function Invoke-EspTool {
    param([string[]]$Arguments, [string]$LogName = 'esptool')

    if (-not (Test-Path $Script:LogDir)) {
        New-Item -ItemType Directory -Path $Script:LogDir -Force | Out-Null
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $log   = Join-Path $Script:LogDir "$stamp-$LogName.log"

    Write-Host ''
    Write-Host "  > esptool $($Arguments -join ' ')" -ForegroundColor DarkGray
    Write-Host ''

    "esptool $($Arguments -join ' ')" | Out-File -FilePath $log -Encoding utf8

    # esptool writes progress and errors to stderr; without this, merging stderr into
    # the pipeline raises NativeCommandError and aborts the script on the first warning.
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Script:EspTool @Arguments 2>&1 | ForEach-Object {
            $line = ConvertTo-NativeLine $_
            Write-Host $line
            $line | Out-File -FilePath $log -Encoding utf8 -Append
        }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }

    Write-Host ''
    Write-Info "Log saved: $log"
    return $code
}

function Get-ChipType {
    param([string]$Port)

    Write-Info 'Identifying the board...'
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& $Script:EspTool --port $Port --connect-attempts 3 chip-id 2>&1 |
                ForEach-Object { ConvertTo-NativeLine $_ }) -join [Environment]::NewLine
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if ($out -match 'Detected chip:\s*([A-Za-z0-9\-]+)') {
        $chip = $Matches[1].ToLower() -replace '-', ''
        Write-Ok "Detected $($Matches[1])"
        return $chip
    }
    Write-Warn2 'Could not identify the chip automatically.'
    Write-Host $out -ForegroundColor DarkGray
    return $null
}

# Bootloader offset differs per chip family.
function Get-BootloaderOffset([string]$Chip) {
    switch -Regex ($Chip) {
        '^esp8266$'        { return '0x0' }
        '^esp32$'          { return '0x1000' }
        '^esp32s2$'        { return '0x1000' }
        '^esp32p4$'        { return '0x2000' }
        default            { return '0x0' }   # S3, C3, C6, C2, H2, ...
    }
}

function Pause-Here([string]$Message = 'Press any key to continue...') {
    Write-Host ''
    Write-Host "  $Message" -ForegroundColor DarkGray
    try {
        [void]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    } catch {
        # Console input not available (redirected / non-interactive host).
        [void](Read-Host)
    }
}
