param(
    [string]$GodotPath = "",
    [switch]$SkipCpp,
    [switch]$SkipGodot,
    [int]$TimeoutSeconds = 20
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

$totalPassed = 0
$totalFailed = 0

function Resolve-GodotExecutable {
    param([string]$ExplicitPath)
    if ($ExplicitPath -and (Test-Path $ExplicitPath)) {
        return (Resolve-Path $ExplicitPath).Path
    }
    if ($env:GODOT_PATH -and (Test-Path $env:GODOT_PATH)) {
        return (Resolve-Path $env:GODOT_PATH).Path
    }
    foreach ($cmdName in @("godot", "godot3", "Godot_v3.6-stable_win64.exe")) {
        $found = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($found) { return $found.Source }
    }
    $candidates = @(
        "$env:USERPROFILE\Downloads\Godot_v3.6-stable_win64\Godot_v3.6-stable_win64.exe",
        "$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\Godot_v3.6-stable_win64.exe",
        "$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe",
        "C:\Program Files\Godot\Godot_v3.6-stable_win64.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c -PathType Leaf) { return $c }
    }
    return ""
}

try {
    Write-Host "=========================================================="
    Write-Host "  G.T.P. - Gekitotsu Turf Pitch | Suite Completa de Tests"
    Write-Host "=========================================================="

    if (-not $SkipCpp) {
        Write-Host "`n--- 1. Tests Unitarios C++17 ---"
        $gpp = Get-Command g++ -ErrorAction SilentlyContinue
        if (-not $gpp) {
            Write-Host "[ERROR] No se encontro 'g++' en el PATH para compilar los tests C++."
            $totalFailed += 3
        } else {
            New-Item -ItemType Directory -Force -Path "build\tests" | Out-Null
            $cppSuites = @(
                @{ Name = "test_ball_physics.cpp"; Sources = @("tests/test_ball_physics.cpp", "src/core/ball_mechanics.cpp", "src/core/football_mechanics.cpp", "src/story/designar_story_tree.cpp", "src/story/gekitotsu_story_manager.cpp"); Out = "build/tests/test_ball_physics.exe" },
                @{ Name = "test_combat_mechanics.cpp"; Sources = @("tests/test_combat_mechanics.cpp", "src/physics/combat/combat_mechanics.cpp", "src/story/designar_story_tree.cpp", "src/story/gekitotsu_story_manager.cpp"); Out = "build/tests/test_combat_mechanics.exe" },
                @{ Name = "test_goal_and_score.cpp"; Sources = @("tests/test_goal_and_score.cpp", "src/core/ball_mechanics.cpp", "src/core/football_mechanics.cpp", "src/story/designar_story_tree.cpp", "src/story/gekitotsu_story_manager.cpp"); Out = "build/tests/test_goal_and_score.exe" }
            )
            foreach ($suite in $cppSuites) {
                $argsList = @("-std=c++17", "-Wall", "-Wextra", "-Wno-unused-parameter", "-Isrc", "-Isrc/core", "-Isrc/designar", "-Isrc/story", "-Isrc/physics") + $suite.Sources + @("-o", $suite.Out)
                & g++ @argsList 2>&1 | Out-Null
                if ($LASTEXITCODE -ne 0) {
                    Write-Host ("  [FAIL] {0,-44} (error de compilacion)" -f $suite.Name)
                    $totalFailed++
                    continue
                }
                $runOut = & $suite.Out 2>&1
                if ($LASTEXITCODE -eq 0) {
                    Write-Host ("  [PASS] {0}" -f $suite.Name)
                    $totalPassed++
                } else {
                    Write-Host ("  [FAIL] {0} (exit $LASTEXITCODE)" -f $suite.Name)
                    $runOut | ForEach-Object { Write-Host "         $_" }
                    $totalFailed++
                }
            }
        }
    }

    if (-not $SkipGodot) {
        Write-Host "`n--- 2. Tests Headless GDScript (Godot 3.6) ---"
        $godot = Resolve-GodotExecutable -ExplicitPath $GodotPath
        if (-not $godot) {
            Write-Host "[ERROR] No se encontro ejecutable de Godot 3.6. Usa -GodotPath <ruta> o define `$env:GODOT_PATH."
            $totalFailed++
        } else {
            Write-Host "Usando Godot: $godot"
            $importDir = Join-Path $ProjectRoot ".import"
            if (-not (Test-Path $importDir) -or ((Get-ChildItem $importDir -ErrorAction SilentlyContinue).Count -lt 5)) {
                Write-Host "[AVISO] La carpeta .import no esta poblada. Abre el proyecto una vez en el editor de Godot 3.6 para importar modelos y texturas antes de ejecutar los tests headless."
            }
            $gdTests = Get-ChildItem "tests\*.gd" | Sort-Object Name
            foreach ($t in $gdTests) {
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = $godot
                $psi.Arguments = "--no-window --quit --path `"$ProjectRoot`" -s tests/$($t.Name)"
                $psi.UseShellExecute = $false
                $psi.RedirectStandardOutput = $true
                $psi.RedirectStandardError = $true
                $proc = [System.Diagnostics.Process]::Start($psi)
                $outTask = $proc.StandardOutput.ReadToEndAsync()
                $errTask = $proc.StandardError.ReadToEndAsync()
                $done = $proc.WaitForExit($TimeoutSeconds * 1000)
                if (-not $done) {
                    $proc.Kill()
                    Write-Host ("  [FAIL] {0,-44} (TIMEOUT > ${TimeoutSeconds}s)" -f $t.Name)
                    $totalFailed++
                    continue
                }
                $errText = $errTask.Result
                $hasErr = ($proc.ExitCode -ne 0) -or ($errText -match "SCRIPT ERROR:|Assertion failed|Can't load the script")
                if (-not $hasErr) {
                    Write-Host ("  [PASS] {0}" -f $t.Name)
                    $totalPassed++
                } else {
                    Write-Host ("  [FAIL] {0} (exit $($proc.ExitCode))" -f $t.Name)
                    ($errText -split "`n" | Where-Object { $_ -match "ERROR:|SCRIPT ERROR:|Assertion" } | Select-Object -First 5) |
                        ForEach-Object { Write-Host ("         {0}" -f $_.Trim()) }
                    $totalFailed++
                }
            }
        }
    }

    Write-Host "`n=========================================================="
    Write-Host ("  RESUMEN: {0} PASSED | {1} FAILED" -f $totalPassed, $totalFailed)
    Write-Host "=========================================================="
    if ($totalFailed -gt 0) { exit 1 }
    exit 0
} finally {
    Pop-Location
}
