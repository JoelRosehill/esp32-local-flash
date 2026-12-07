# Compile a sketch from projects\ into firmware\<name>\ using the portable toolchain.
param([string]$Project)

. (Join-Path $PSScriptRoot 'common.ps1')

$Cli      = Join-Path $Script:Root 'build-env\bin\arduino-cli.exe'
$CliCfg   = Join-Path $Script:Root 'build-env\arduino-cli.yaml'
$Projects = Join-Path $Script:Root 'projects'

Write-Head 'Build firmware'

if (-not (Test-Path $Cli)) { Write-Err 'build-env\ is missing - copy the whole folder.'; Pause-Here; return }

$list = @(Get-ChildItem -LiteralPath $Projects -Directory | Where-Object {
    Test-Path (Join-Path $_.FullName "$($_.Name).ino") })
if ($list.Count -eq 0) { Write-Err "No sketches in $Projects"; Pause-Here; return }

$proj = $null
if ($Project) { $proj = $list | Where-Object { $_.Name -eq $Project } | Select-Object -First 1 }
if (-not $proj) {
    if ($list.Count -eq 1) { $proj = $list[0] }
    else {
        for ($i = 0; $i -lt $list.Count; $i++) { Write-Host ("   {0,2}) {1}" -f ($i + 1), $list[$i].Name) }
        $ans = Read-Host '  Choose a project by number'
        if (-not ($ans -match '^\d+$') -or [int]$ans -lt 1 -or [int]$ans -gt $list.Count) {
            Write-Err 'Invalid choice.'; Pause-Here; return
        }
        $proj = $list[[int]$ans - 1]
    }
}
$name = $proj.Name

# Board settings live next to the sketch, so each project can target its own board.
$fqbn = 'esp32:esp32:esp32'
$boardFile = Join-Path $proj.FullName 'board.txt'
if (Test-Path $boardFile) {
    $line = Get-Content -LiteralPath $boardFile | Where-Object { $_ -match '^\s*fqbn\s*=' } | Select-Object -First 1
    if ($line) { $fqbn = ($line -split '=', 2)[1].Trim() }
}

$buildDir = Join-Path $Script:Root "build-env\build\$name"
$outDir   = Join-Path $Script:FirmwareDir $name

Write-Ok "Project : $name"
Write-Info "Board   : $fqbn"

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $Cli --config-file $CliCfg compile --fqbn $fqbn --build-path $buildDir $proj.FullName 2>&1 |
        ForEach-Object { Write-Host (ConvertTo-NativeLine $_) }
    $code = $LASTEXITCODE
} finally { $ErrorActionPreference = $prevEap }

if ($code -ne 0) { Write-Err "Build failed (exit $code)."; Pause-Here; return }

$merged = Join-Path $buildDir "$name.ino.merged.bin"
if (-not (Test-Path $merged)) { Write-Err "Build finished but $merged was not produced."; Pause-Here; return }

if (Test-Path $outDir) { Get-ChildItem -LiteralPath $outDir -Filter *.bin | Remove-Item -Force }
else { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
Copy-Item -LiteralPath $merged -Destination (Join-Path $outDir "$name.merged.bin")

Write-Host ''
Write-Ok "Built: firmware\$name\$name.merged.bin"
Write-Info 'Flash it with menu option 1.'
Pause-Here
