# Genera los modelos, las imágenes y los vídeos, y comprueba el resultado. Los pasos que no
# dependen entre sí van a la vez.
#   powershell -File art/build.ps1 -Godot "C:\ruta\Godot_console.exe" [-SkipImages]
param(
    [string]$Blender = "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
    [string]$Godot = "",
    [switch]$SkipImages
)
$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) "btr-art"
New-Item -ItemType Directory -Force $work | Out-Null
$failed = 0

function Invoke-All([object[]]$jobs) {
    $running = foreach ($job in $jobs) {
        $log = Join-Path $work "$($job.Name).log"
        $list = @("--background", "--factory-startup", "--python-exit-code", "1", "--python", "`"$root\art\source\$($job.Script)`"", "--") + $job.Args
        $process = Start-Process $Blender $list -PassThru -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WorkingDirectory $root
        $null = $process.Handle   # sin esto, PowerShell no guarda el código de salida
        [pscustomobject]@{ Name = $job.Name; Process = $process; Log = $log }
    }
    foreach ($item in $running) {
        $item.Process.WaitForExit()
        Get-Content $item.Log -Encoding UTF8 | Select-String "FALLO|fallos|Error|Traceback" | ForEach-Object { "  $($item.Name): $_" }
        if ($item.Process.ExitCode -ne 0) { $script:failed++; "  $($item.Name) ha fallado. Registro: $($item.Log)" }
    }
}

"Modelos y comprobaciones"
$jobs = @("character", "compact_4x4", "compact_4x4_reference", "shovel tamper", "rake chainsaw pickaxe", "places", "scenery") |
    ForEach-Object { @{ Name = ($_ -replace " ", "_"); Script = "build.py"; Args = $_ -split " " } }
$jobs += @{ Name = "checks"; Script = "checks.py"; Args = @() }
$jobs += @{ Name = "expected"; Script = "expected_bones.py"; Args = @("`"$work\expected.json`"") }
Invoke-All $jobs

# Los que ya usa el juego. Uno nuevo se copia a mano la primera vez.
if (-not $failed) {
    Get-ChildItem "$root\resources\models\*.glb" | ForEach-Object { Copy-Item "$root\art\export\$($_.Name)" $_.FullName -Force }
}

if ($Godot) {
    "Importación en Godot"
    $project = Join-Path $work "godot"
    New-Item -ItemType Directory -Force $project | Out-Null
    Copy-Item "$root\art\export\*.glb", "$work\expected.json", "$root\art\source\verify_import.gd" $project -Force
    [IO.File]::WriteAllText("$project\project.godot", "config_version=5`n[importer_defaults]`nscene={`n""animation/fps"": 40.0`n}`n")
    & $Godot --headless --path $project --import *> "$work\import.log"
    & $Godot --headless --path $project --script res://verify_import.gd 2>$null | Select-String "FALLO|fallos"
    if ($LASTEXITCODE -ne 0) { $failed++ }
}

if (-not $SkipImages) {
    "Imágenes y vídeos"
    $names = & "$PSScriptRoot\source\clip_names.ps1"
    $groups = 5
    foreach ($kind in "strips", "videos") {
        $jobs = @()
        if ($kind -eq "strips") {
            $jobs += @{ Name = "catalog"; Script = "catalog.py"; Args = @("docs/images/models", "character", "tools", "vehicle", "scale", "places") }
            $jobs += @{ Name = "catalog2"; Script = "catalog.py"; Args = @("docs/images/models", "boards", "forest", "rocks", "wood", "scene") }
        }
        for ($g = 0; $g -lt $groups; $g++) {
            $part = @(for ($i = $g; $i -lt $names.Count; $i += $groups) { $names[$i] })
            $extra = @("docs/images/animations")
            if ($kind -eq "videos") { $extra = @("art/reference", "--video") }
            $jobs += @{ Name = "$kind$g"; Script = "references.py"; Args = $extra + $part }
        }
        Invoke-All $jobs
    }
}
if ($failed) { "Terminado con $failed fallos"; exit 1 }
"Terminado sin fallos"
