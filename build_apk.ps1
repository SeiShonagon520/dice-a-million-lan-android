param(
    [switch]$SkipPatch,
    [string]$JdkHome = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot",
    [string]$AndroidSdk = "C:\Users\L\AppData\Local\Android\Sdk"
)

$ErrorActionPreference = "Stop"
$RootDir = $PSScriptRoot

$OrigWin = Join-Path $RootDir "extracted\data_orig.win"
$PatchScript = Join-Path $RootDir "mod\android_lan\patch_android_lan.csx"
$UtmtCli = Join-Path $RootDir "tools\utmt-cli\UndertaleModCli.exe"
$PatchedDroid = Join-Path $RootDir "extracted\game.droid"
$RunnerDir = Join-Path $RootDir "tools\AndroidRunnerBuild"
$AssetsDroid = Join-Path $RunnerDir "com.countlessnights.diceamillionlan\src\main\assets\game.droid"
$PrimaryKeystore = Join-Path $RootDir "tools\android.keystore"
$BackupKeystore = Join-Path $RootDir "keystore\android.keystore"
$LocalProps = Join-Path $RunnerDir "local.properties"
$OutputDir = Join-Path $RootDir "output"
$ReleaseApk = Join-Path $RunnerDir "com.countlessnights.diceamillionlan\build\outputs\apk\release\com.countlessnights.diceamillionlan-release.apk"
$FinalApk = Join-Path $OutputDir "DiceAMillion-LAN-v1.1.0.8.apk"
$ApkSigner = Join-Path $AndroidSdk "build-tools\35.0.0\apksigner.bat"

Write-Host "=== Dice A Million Android LAN Build ===" -ForegroundColor Cyan

# Ensure primary keystore exists (auto-restore from local backup if needed)
if (-not (Test-Path $PrimaryKeystore)) {
    if (Test-Path $BackupKeystore) {
        Write-Host "[Keystore] Restoring tools\android.keystore from keystore\android.keystore..." -ForegroundColor Yellow
        Copy-Item $BackupKeystore $PrimaryKeystore -Force
    } else {
        throw "Missing signing keystore at $PrimaryKeystore and backup at $BackupKeystore."
    }
}

# Ensure Android SDK local.properties exists
if (-not (Test-Path $LocalProps) -and (Test-Path $AndroidSdk)) {
    $EscapedSdk = $AndroidSdk.Replace("\", "\\").Replace(":", "\:")
    Set-Content -Path $LocalProps -Value "sdk.dir=$EscapedSdk" -Encoding ASCII
}

if (Test-Path $JdkHome) {
    $env:JAVA_HOME = $JdkHome
} elseif (-not $env:JAVA_HOME) {
    throw "JDK 17 not found at $JdkHome and JAVA_HOME is unset."
}

if (-not $SkipPatch) {
    foreach ($req in @($OrigWin, $PatchScript, $UtmtCli)) {
        if (-not (Test-Path $req)) {
            throw "Required file missing for UTMT patch: $req"
        }
    }
    Write-Host "[1/4] Patching data_orig.win with patch_android_lan.csx..." -ForegroundColor Green
    "" | & $UtmtCli load $OrigWin --scripts $PatchScript -o $PatchedDroid --overwrite -v
    if ($LASTEXITCODE -ne 0) {
        throw "UndertaleModCli failed with exit code $LASTEXITCODE."
    }
} else {
    Write-Host "[1/4] Skipping UTMT patch (-SkipPatch)." -ForegroundColor Yellow
    if (-not (Test-Path $PatchedDroid)) {
        throw "Patched game.droid not found at $PatchedDroid."
    }
}

Write-Host "[2/4] Syncing game.droid to Gradle assets..." -ForegroundColor Green
Copy-Item $PatchedDroid $AssetsDroid -Force

Write-Host "[3/4] Running Gradle assembleRelease..." -ForegroundColor Green
Push-Location $RunnerDir
try {
    & .\gradlew.bat assembleRelease --no-daemon
    if ($LASTEXITCODE -ne 0) {
        throw "Gradle assembleRelease failed with exit code $LASTEXITCODE."
    }
} finally {
    Pop-Location
}

if (-not (Test-Path $ReleaseApk)) {
    throw "Expected release APK not found at $ReleaseApk."
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
Copy-Item $ReleaseApk $FinalApk -Force

Write-Host "[4/4] Verifying APK signature..." -ForegroundColor Green
if (Test-Path $ApkSigner) {
    & $ApkSigner verify --print-certs $FinalApk
    if ($LASTEXITCODE -ne 0) {
        throw "apksigner verify failed with exit code $LASTEXITCODE."
    }
} else {
    Write-Host "[Warn] apksigner.bat not found at $ApkSigner; skipping verify." -ForegroundColor Yellow
}

$ApkInfo = Get-Item $FinalApk
Write-Host "Build succeeded: $($ApkInfo.FullName) ($([Math]::Round($ApkInfo.Length / 1MB, 2)) MB)" -ForegroundColor Cyan
