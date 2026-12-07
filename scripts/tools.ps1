param([ValidateSet('info','erase','backup','ports')][string]$Action = 'info')

. (Join-Path $PSScriptRoot 'common.ps1')
Assert-Tooling

switch ($Action) {

  'ports' {
      Write-Head 'Serial ports'
      $ports = @(Get-ComPorts)
      if ($ports.Count -eq 0) {
          Write-Err 'None found.'
          Write-Info 'Use a data USB cable, and check TROUBLESHOOTING.md about drivers.'
      } else {
          foreach ($p in $ports) {
              $tag = '  '
              if ($p.Likely) { $tag = '* ' }
              Write-Host ("   {0}{1,-7} {2}" -f $tag, $p.Port, $p.Name)
          }
          Write-Info '(* = looks like a USB-serial adapter / ESP board)'
      }
      Pause-Here
  }

  'info' {
      Write-Head 'Board info'
      $port = Select-ComPort
      if (-not $port) { Pause-Here; break }
      [void](Invoke-EspTool -LogName 'info' -Arguments @('--port', $port, 'flash-id'))
      [void](Invoke-EspTool -LogName 'mac'  -Arguments @('--port', $port, 'read-mac'))
      Pause-Here
  }

  'erase' {
      Write-Head 'Erase entire flash'
      Write-Warn2 'This wipes the firmware AND all stored settings (NVS, WiFi credentials, SPIFFS).'
      $ok = Read-Host '  Type ERASE to confirm'
      if ($ok -cne 'ERASE') { Write-Info 'Cancelled.'; Pause-Here; break }
      $port = Select-ComPort
      if (-not $port) { Pause-Here; break }
      $code = Invoke-EspTool -LogName 'erase' -Arguments @('--port', $port, 'erase-flash')
      if ($code -eq 0) { Write-Ok 'Flash erased.' } else { Write-Err "Erase failed (exit $code)." }
      Pause-Here
  }

  'backup' {
      Write-Head 'Back up the current flash contents'
      $port = Select-ComPort
      if (-not $port) { Pause-Here; break }

      $size = Read-Host '  Flash size to read [4MB]'
      if ([string]::IsNullOrWhiteSpace($size)) { $size = '4MB' }
      $bytes = @{ '1MB'='0x100000'; '2MB'='0x200000'; '4MB'='0x400000'
                  '8MB'='0x800000'; '16MB'='0x1000000' }[$size.ToUpper()]
      if (-not $bytes) { Write-Err 'Use one of: 1MB 2MB 4MB 8MB 16MB'; Pause-Here; break }

      $backupDir = Join-Path $Script:Root 'backups'
      if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
      $out = Join-Path $backupDir ("backup-{0}-{1}.bin" -f $size, (Get-Date -Format 'yyyyMMdd-HHmmss'))

      $code = Invoke-EspTool -LogName 'backup' -Arguments @(
          '--port', $port, '--baud', '460800', 'read-flash', '0x0', $bytes, $out)
      if ($code -eq 0) {
          Write-Ok "Saved: $out"
          Write-Info 'To restore it later: put it in its own folder under firmware\ and flash it (it writes to 0x0).'
      } else { Write-Err "Backup failed (exit $code)." }
      Pause-Here
  }
}
