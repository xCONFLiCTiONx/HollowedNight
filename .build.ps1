param(
    [ValidateSet("Release", "Debug")]
    [string]$Configuration = "Release",
    [switch]$Install,
    [switch]$Launch,
    [switch]$Run,
    [string]$Device = "",
    [switch]$SkipImport
)

Clear-Host

$ErrorActionPreference = "Stop"

if ($Run) {
    $Install = $true
    $Launch = $true
}

$ProjectRoot = $PSScriptRoot
$BuildDir = Join-Path $ProjectRoot "build"
$PresetFile = Join-Path $ProjectRoot "export_presets.cfg"
$ActivityName = "com.godot.game.GodotAppLauncher"

if (-not (Test-Path $PresetFile)) {
    Write-Error "Missing export_presets.cfg in $ProjectRoot. Copy export_presets.cfg.example to export_presets.cfg and configure your keystore."
    exit 1
}

$PackageId = "cc.xconflictionx.hollowednight"
$PkgMatch = Select-String -Path $PresetFile -Pattern '^\s*package/unique_name\s*=\s*"([^"]+)"' | Select-Object -First 1
if ($PkgMatch -and $PkgMatch.Matches.Count -gt 0) {
    $PackageId = $PkgMatch.Matches[0].Groups[1].Value
}

function Find-GodotConsole {
    $candidates = @(
        (Get-Command "godot" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
        (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64.exe")
    )
    $localGodotDir = Join-Path $env:LOCALAPPDATA "Programs\Godot"
    if (Test-Path $localGodotDir) {
        $found = Get-ChildItem -Path $localGodotDir -Filter "*console.exe" -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
        if ($found) { $candidates = @($found.FullName) + $candidates }
    }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    return $null
}

$GodotExe = Find-GodotConsole
if (-not $GodotExe) {
    Write-Error "Godot 4.7.x executable not found. Install Godot or add it to PATH."
    exit 1
}

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

$ApkName = if ($Configuration -eq "Release") { "HollowedNight-Release.apk" } else { "HollowedNight-Debug.apk" }
$ApkPath = Join-Path $BuildDir $ApkName

Write-Host "=== HollowedNight Android Build ($Configuration) ===" -ForegroundColor Cyan
Write-Host "Project : $ProjectRoot"
Write-Host "Godot   : $GodotExe"
Write-Host "Output  : $ApkPath"

if (-not $SkipImport) {
    Write-Host "`n[1/3] Importing Godot project resources..." -ForegroundColor Yellow
    & $GodotExe --headless --path $ProjectRoot --import
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Godot resource import failed with exit code $LASTEXITCODE"
        exit $LASTEXITCODE
    }
}

Write-Host "`n[2/3] Exporting Android APK ($Configuration)..." -ForegroundColor Yellow
$ExportFlag = if ($Configuration -eq "Release") { "--export-release" } else { "--export-debug" }
& $GodotExe --headless --path $ProjectRoot $ExportFlag "Android" $ApkPath
if ($LASTEXITCODE -ne 0) {
    Write-Error "Godot Android export failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

if (-not (Test-Path $ApkPath)) {
    Write-Error "Expected APK artifact was not produced at $ApkPath"
    exit 1
}
$ApkInfo = Get-Item $ApkPath
if ($ApkInfo.Length -lt 1048576) {
    Write-Error "Exported APK appears invalid or truncated ($($ApkInfo.Length) bytes)."
    exit 1
}
$SizeMb = [math]::Round($ApkInfo.Length / 1MB, 2)
Write-Host "APK verified: $ApkPath ($SizeMb MB)" -ForegroundColor Green

if ($Install -or $Launch) {
    $Adb = Get-Command "adb" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue
    if (-not $Adb) {
        $DefaultAdb = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
        if (Test-Path $DefaultAdb) { $Adb = $DefaultAdb }
    }
    if (-not $Adb) {
        Write-Error "adb not found in PATH or Android SDK platform-tools."
        exit 1
    }

    $AdbTargetArgs = @()
    if (-not [string]::IsNullOrWhiteSpace($Device)) {
        $AdbTargetArgs = @("-s", $Device)
    }

    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $null = & $Adb start-server 2>$null
    $DevLines = & $Adb devices 2>$null
    $ErrorActionPreference = $prevPref
    $Connected = $DevLines | Select-String -Pattern "\tdevice$"
    if (-not $Connected) {
        Write-Error "No online Android device/emulator detected via adb."
        exit 1
    }

    if ($Install) {
        Write-Host "`n[3/3] Installing APK via adb..." -ForegroundColor Yellow
        & $Adb @AdbTargetArgs install -r $ApkPath
        if ($LASTEXITCODE -ne 0) {
            Write-Error "adb install failed with exit code $LASTEXITCODE"
            exit $LASTEXITCODE
        }
        Write-Host "Installed $PackageId successfully." -ForegroundColor Green
    }

    if ($Launch) {
        Write-Host "`nLaunching $PackageId..." -ForegroundColor Yellow
        & $Adb @AdbTargetArgs shell am force-stop $PackageId
        & $Adb @AdbTargetArgs shell am start -n "$PackageId/$ActivityName"
        if ($LASTEXITCODE -ne 0) {
            Write-Error "adb launch failed with exit code $LASTEXITCODE"
            exit $LASTEXITCODE
        }
        Write-Host "HollowedNight launched on device." -ForegroundColor Green
    }
}

Write-Host "`nDone." -ForegroundColor Cyan
exit 0
