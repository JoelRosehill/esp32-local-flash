# Firmware discovery + manifest parsing.
# A "firmware set" is any sub-folder of firmware\ (or firmware\ itself) with .bin files.

function Read-FlashManifest([string]$Path) {
    # flash.txt format:
    #   # comment
    #   chip = esp32
    #   baud = 460800
    #   flash_mode = dio
    #   flash_freq = 40m
    #   flash_size = detect
    #   0x0      bootloader.bin
    #   0x10000  firmware.bin
    $m = [pscustomobject]@{
        Chip = $null; Baud = $null; FlashMode = $null
        FlashFreq = $null; FlashSize = $null; Parts = @()
    }
    foreach ($raw in (Get-Content -LiteralPath $Path)) {
        $line = $raw.Trim()
        if (-not $line -or $line.StartsWith('#') -or $line.StartsWith(';')) { continue }
        if ($line -match '^\s*([A-Za-z_]+)\s*=\s*(.+?)\s*$') {
            $k = $Matches[1].ToLower(); $v = $Matches[2]
            switch ($k) {
                'chip'       { $m.Chip      = $v }
                'baud'       { $m.Baud      = $v }
                'flash_mode' { $m.FlashMode = $v }
                'flash_freq' { $m.FlashFreq = $v }
                'flash_size' { $m.FlashSize = $v }
            }
            continue
        }
        if ($line -match '^(0[xX][0-9A-Fa-f]+|\d+)\s+(.+?)\s*$') {
            $m.Parts += ,@($Matches[1], $Matches[2].Trim('"'))
        }
    }
    return $m
}

function Get-FirmwareSets {
    $sets = @()
    if (-not (Test-Path $Script:FirmwareDir)) { return $sets }

    $dirs = @(Get-ChildItem -LiteralPath $Script:FirmwareDir -Directory -ErrorAction SilentlyContinue)
    $dirs = @($dirs) + @(Get-Item -LiteralPath $Script:FirmwareDir)

    foreach ($d in $dirs) {
        $bins = @(Get-ChildItem -LiteralPath $d.FullName -Filter *.bin -File -ErrorAction SilentlyContinue)
        if ($bins.Count -eq 0) { continue }
        $name = $d.FullName
        if ($d.FullName -eq $Script:FirmwareDir) { $name = '(loose files in firmware\)' }
        else { $name = $d.Name }
        $sets += [pscustomobject]@{
            Name     = $name
            Path     = $d.FullName
            Bins     = $bins
            Manifest = (Join-Path $d.FullName 'flash.txt')
        }
    }
    return $sets
}

# Work out offset/file pairs for a firmware set.
function Resolve-FlashPlan {
    param($Set, [string]$Chip)

    $plan = [pscustomobject]@{
        Parts = @(); Chip = $Chip; Baud = $null
        FlashMode = $null; FlashFreq = $null; FlashSize = $null
        Source = 'auto-detected'
    }

    if (Test-Path $Set.Manifest) {
        $m = Read-FlashManifest $Set.Manifest
        $plan.Baud = $m.Baud; $plan.FlashMode = $m.FlashMode
        $plan.FlashFreq = $m.FlashFreq; $plan.FlashSize = $m.FlashSize
        if ($m.Chip) { $plan.Chip = $m.Chip }
        if ($m.Parts.Count -gt 0) {
            foreach ($p in $m.Parts) {
                $f = Join-Path $Set.Path $p[1]
                if (-not (Test-Path $f)) { throw "flash.txt refers to a missing file: $($p[1])" }
                $plan.Parts += ,@($p[0], $f)
            }
            $plan.Source = 'flash.txt'
            return $plan
        }
    }

    $bins = $Set.Bins

    # Case 1: a single .bin, or an obvious merged/combined image -> write at 0x0.
    $merged = @($bins | Where-Object { $_.Name -match 'merged|combined|full|factory' })
    if ($merged.Count -eq 1) {
        $plan.Parts += ,@('0x0', $merged[0].FullName)
        $plan.Source = 'single merged image'
        return $plan
    }
    if ($bins.Count -eq 1) {
        $plan.Parts += ,@('0x0', $bins[0].FullName)
        $plan.Source = 'single image'
        return $plan
    }

    # Case 2: Arduino / ESP-IDF style multi-file layout.
    $boot = @($bins | Where-Object { $_.Name -match '^bootloader' })
    $ptab = @($bins | Where-Object { $_.Name -match 'partition' })
    $ota  = @($bins | Where-Object { $_.Name -match 'boot_app0' })
    $spiffs = @($bins | Where-Object { $_.Name -match 'spiffs|littlefs|filesystem' })
    $app  = @($bins | Where-Object {
        $_.Name -notmatch '^bootloader' -and $_.Name -notmatch 'partition' -and
        $_.Name -notmatch 'boot_app0'   -and $_.Name -notmatch 'spiffs|littlefs|filesystem'
    })

    if ($boot.Count -eq 1 -and $app.Count -eq 1) {
        if (-not $plan.Chip) {
            throw "This firmware has separate bootloader/app files, so the chip type must be known. Connect the board first, or add 'chip = esp32' to a flash.txt in that folder."
        }
        $bootOffset = Get-BootloaderOffset $plan.Chip
        $plan.Parts += ,@($bootOffset, $boot[0].FullName)
        if ($ptab.Count -eq 1) { $plan.Parts += ,@('0x8000', $ptab[0].FullName) }
        if ($ota.Count  -eq 1) { $plan.Parts += ,@('0xe000', $ota[0].FullName) }
        $plan.Parts += ,@('0x10000', $app[0].FullName)
        if ($spiffs.Count -eq 1) {
            Write-Warn2 "$($spiffs[0].Name) found but its offset is partition-table specific."
            Write-Info  'Add it to flash.txt with the right offset if you need it flashed.'
        }
        $plan.Source = 'standard Arduino/IDF layout'
        return $plan
    }

    throw "Can't work out the flash layout for '$($Set.Name)'. Create a flash.txt in that folder (see firmware\README.txt)."
}
