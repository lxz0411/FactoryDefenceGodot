# Run from any directory with a Godot 4.8 editor executable.
[CmdletBinding()]
param(
    [string]$Godot = "godot",
    [string[]]$Only = @(),
    [switch]$SkipImport
)
$ErrorActionPreference = "Stop"
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$engine = (Get-Command $Godot -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$checks = @(
    "resources", "geometry", "blueprints", "ice_shelf", "cryogenics", "polar_fx", "polar_campaign", "audio", "outskirts", "landmarks", "geography", "profile", "players", "archive",
    "delete_slots", "delete_dialog", "title_selection", "stage_choice", "layout", "motion", "arrival", "balance", "browser_saves",
    "arsenal", "contributions", "seismic", "arc_links", "refit_queue", "wrecks", "destruction_fx", "advance_prep", "inspector_wheel", "serial_clicks", "upgrade_preview", "facility_preview", "shortages", "pulse_ui", "firepower", "seismic_fx",
    "specializations", "drill", "campaign", "seismic_campaign", "tablet", "seismic_ui", "launch", "dialogs",
    "manual", "inspection", "operations", "gm", "touch", "handheld", "health", "tutorials",
    "render_modes", "field_drill", "field_dunes",
    "lesson_balance", "deposits", "industry_balance", "opening", "supply_probe"
)
if ($Only.Count) {
    foreach ($item in $Only) {
        if ($item -cnotin $checks) { throw "Unknown test $item" }
    }
    $checks = $Only
}
$logs = Join-Path ([IO.Path]::GetTempPath()) ("ashen-orbit-" + [guid]::NewGuid().ToString("N"))
$profileData = Join-Path $logs "profile"
New-Item -ItemType Directory -Path $profileData | Out-Null
$priorAppData = $env:APPDATA
$priorEncoding = [Console]::OutputEncoding
$elapsed = [Diagnostics.Stopwatch]::StartNew()

function Invoke-OrbitCheck {
    param([string]$Name, [string[]]$EngineArgs)
    $log = Join-Path $logs "$Name.log"
    $output = Join-Path $logs "$Name-console.txt"
    & $engine --headless --path $project --log-file $log @EngineArgs 2>&1 |
        Out-File -LiteralPath $output -Width 600 -Encoding utf8
    $status = $LASTEXITCODE
    $text = Get-Content -LiteralPath $output -Raw -Encoding utf8
    if (Test-Path -LiteralPath $log) {
        $text += [Environment]::NewLine + (Get-Content -LiteralPath $log -Raw -Encoding utf8)
    }
    $result = ($text -split "\r?\n" | Where-Object { $_ -match "^PASS " } | Select-Object -First 1)
    if ($status -ne 0 -or $text -match "(?m)^(SCRIPT ERROR|ERROR|FAIL|SHADER ERROR)" -or ($Name -ne "import" -and !$result)) {
        Write-Output $text
        throw "$Name failed, see $output and $log"
    }
    if (!$result) { $result = "PASS imported project" }
    Write-Output ("{0,-18} {1}" -f $Name, $result)
}

try {
    $env:APPDATA = $profileData
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    Write-Output "Logs in $logs"
    if (!$SkipImport) { Invoke-OrbitCheck "import" @("--import", "--quiet") }
    foreach ($item in $checks) {
        Invoke-OrbitCheck $item @("--resolution", "1440x900", "--fixed-fps", "60", "--quit-after", "50000", "--script", "tests/$item.gd")
    }
    Write-Output ("PASS {0} test suites in {1:N1} seconds" -f $checks.Count, $elapsed.Elapsed.TotalSeconds)
}
finally {
    $env:APPDATA = $priorAppData
    [Console]::OutputEncoding = $priorEncoding
}
