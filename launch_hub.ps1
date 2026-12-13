$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$HubPath = Join-Path $RepoRoot "hub"

$GodotCandidates = @(
    "C:\Users\baxte\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe",
    "godot4",
    "godot"
)

$GodotExe = $null
foreach ($cand in $GodotCandidates) {
    if (Test-Path $cand) {
        $GodotExe = $cand
        break
    }
    $cmd = Get-Command $cand -ErrorAction SilentlyContinue
    if ($cmd) {
        $GodotExe = $cmd.Source
        break
    }
}

if (-not $GodotExe) {
    Write-Error "Could not find Godot 4 executable. Please install Godot 4 or update launch_hub.ps1."
    exit 1
}

Write-Host "Launching Cozy OS: Otherworld Hub..."
& $GodotExe --path $HubPath
