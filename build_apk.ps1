param(
    [switch]$SkipPatch,
    [string]$GameDir = "",
    [string]$JdkHome = "",
    [string]$AndroidSdk = ""
)

$ErrorActionPreference = "Stop"
$RootDir = $PSScriptRoot
$env:DICE_MOD_GML_DIR = Join-Path $RootDir "mod\android_lan\gml"

$ExtractedDir = Join-Path $RootDir "extracted"
$OrigWin = Join-Path $ExtractedDir "data_orig.win"
$PatchScript = Join-Path $RootDir "mod\android_lan\patch_android_lan.csx"
$UtmtCli = Join-Path $RootDir "tools\utmt-cli\UndertaleModCli.exe"
$PatchedDroid = Join-Path $ExtractedDir "game.droid"
$RunnerDir = Join-Path $RootDir "tools\AndroidRunnerBuild"
$AssetsDir = Join-Path $RunnerDir "com.countlessnights.diceamillionlan\src\main\assets"
$AssetsDroid = Join-Path $AssetsDir "game.droid"
$PrimaryKeystore = Join-Path $RootDir "tools\android.keystore"
$BackupKeystore = Join-Path $RootDir "keystore\android.keystore"
$LocalProps = Join-Path $RunnerDir "local.properties"
$OutputDir = Join-Path $RootDir "output"
$ReleaseApk = Join-Path $RunnerDir "com.countlessnights.diceamillionlan\build\outputs\apk\release\com.countlessnights.diceamillionlan-release.apk"
$FinalApk = Join-Path $OutputDir "DiceAMillion-LAN-v1.1.0.8.apk"

Write-Host "=== Dice A Million Android LAN One-Click Build ===" -ForegroundColor Cyan

# 1. Auto-detect JDK 17
if (-not $JdkHome -or -not (Test-Path $JdkHome)) {
    $jdkCandidates = @(
        $env:JAVA_HOME,
        "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot",
        (Get-ChildItem "C:\Program Files\Microsoft\jdk-17*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName),
        (Get-ChildItem "C:\Program Files\Eclipse Adoptium\jdk-17*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName),
        (Get-ChildItem "C:\Program Files\Java\jdk-17*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName)
    ) | Where-Object { $_ -and (Test-Path (Join-Path $_ "bin\java.exe")) }
    if ($jdkCandidates) {
        $JdkHome = $jdkCandidates[0]
    }
}
if ($JdkHome -and (Test-Path $JdkHome)) {
    $env:JAVA_HOME = $JdkHome
    Write-Host "[Env] JAVA_HOME = $JdkHome" -ForegroundColor DarkGray
} elseif (-not $env:JAVA_HOME) {
    throw "JDK 17 not found. Please install JDK 17 (e.g. Microsoft OpenJDK 17) or pass -JdkHome `"C:\path\to\jdk-17`"."
}

# 2. Auto-detect Android SDK
if (-not $AndroidSdk -or -not (Test-Path $AndroidSdk)) {
    $sdkCandidates = @(
        $env:ANDROID_HOME,
        $env:ANDROID_SDK_ROOT,
        (Join-Path $env:LOCALAPPDATA "Android\Sdk"),
        "C:\Android\Sdk"
    ) | Where-Object { $_ -and (Test-Path $_) }
    if ($sdkCandidates) {
        $AndroidSdk = $sdkCandidates[0]
    }
}
if ($AndroidSdk -and (Test-Path $AndroidSdk)) {
    Write-Host "[Env] Android SDK = $AndroidSdk" -ForegroundColor DarkGray
    if (-not (Test-Path $LocalProps)) {
        $EscapedSdk = $AndroidSdk.Replace("\", "\\").Replace(":", "\:")
        Set-Content -Path $LocalProps -Value "sdk.dir=$EscapedSdk" -Encoding ASCII
    }
} else {
    throw "Android SDK not found. Please install Android SDK (build-tools + android-35) or pass -AndroidSdk `"C:\path\to\Sdk`"."
}

# 3. Auto-detect Steam PC game directory & import required game assets if missing
if (-not $GameDir) {
    $steamCandidates = @(
        "C:\Program Files (x86)\Steam\steamapps\common\Dice A Million",
        "D:\SteamLibrary\steamapps\common\Dice A Million",
        "E:\SteamLibrary\steamapps\common\Dice A Million",
        "D:\Game\Dice A Million\Dice A Million"
    ) | Where-Object { (Test-Path $_) -and (Test-Path ([System.IO.Path]::Combine($_, "data.win"))) }
    if ($steamCandidates) {
        $GameDir = $steamCandidates[0]
    }
}

New-Item -ItemType Directory -Force -Path $ExtractedDir | Out-Null
New-Item -ItemType Directory -Force -Path $AssetsDir | Out-Null

if ($GameDir -and (Test-Path (Join-Path $GameDir "data.win"))) {
    if (-not (Test-Path $OrigWin)) {
        Write-Host "[Assets] Copying data.win -> extracted\data_orig.win ..." -ForegroundColor Yellow
        Copy-Item (Join-Path $GameDir "data.win") $OrigWin -Force
    }
    foreach ($assetFile in @("mus.dat", "snd.dat")) {
        $src = Join-Path $GameDir $assetFile
        $dst = Join-Path $AssetsDir $assetFile
        if ((Test-Path $src) -and -not (Test-Path $dst)) {
            Write-Host "[Assets] Syncing $assetFile -> Gradle assets..." -ForegroundColor Yellow
            Copy-Item $src $dst -Force
        }
    }
    foreach ($assetSub in @("resources", "text")) {
        $src = Join-Path $GameDir $assetSub
        $dst = Join-Path $AssetsDir $assetSub
        if ((Test-Path $src) -and -not (Test-Path $dst)) {
            Write-Host "[Assets] Syncing $assetSub\ -> Gradle assets..." -ForegroundColor Yellow
            Copy-Item $src $dst -Recurse -Force
        }
    }
}

# 4. Ensure signing keystore exists (restore backup or auto-generate for first-time users)
if (-not (Test-Path $PrimaryKeystore)) {
    if (Test-Path $BackupKeystore) {
        Write-Host "[Keystore] Restoring tools\android.keystore from keystore\android.keystore..." -ForegroundColor Yellow
        Copy-Item $BackupKeystore $PrimaryKeystore -Force
    } else {
        $keytool = Join-Path $env:JAVA_HOME "bin\keytool.exe"
        if (-not (Test-Path $keytool)) {
            throw "Missing signing keystore and keytool.exe not found at $keytool."
        }
        Write-Host "[Keystore] First-time build detected: generating local signing keystore at tools\android.keystore..." -ForegroundColor Yellow
        New-Item -ItemType Directory -Force -Path (Split-Path $PrimaryKeystore) | Out-Null
        & $keytool -genkeypair -keystore $PrimaryKeystore -storetype PKCS12 -alias default_alias -storepass android -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=DiceAMillionLAN,O=LocalBuild,C=CN"
        if ($LASTEXITCODE -ne 0) {
            throw "keytool failed to generate keystore."
        }
    }
}

# 5. Patch data_orig.win -> game.droid
if (-not $SkipPatch) {
    if (-not (Test-Path $OrigWin)) {
        throw "Missing extracted\data_orig.win! Please copy Steam PC Dice A Million's data.win to extracted\data_orig.win, or pass -GameDir `"<Steam Game Folder>`"."
    }
    if (-not (Test-Path $UtmtCli)) {
        throw "Missing UndertaleModCli.exe at $UtmtCli! Download UndertaleModCli v0.9.2.0+ and extract to tools\utmt-cli\."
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
$ApkSigner = Get-ChildItem (Join-Path $AndroidSdk "build-tools\*\apksigner.bat") -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if ($ApkSigner -and (Test-Path $ApkSigner)) {
    & $ApkSigner verify --print-certs $FinalApk
    if ($LASTEXITCODE -ne 0) {
        throw "apksigner verify failed with exit code $LASTEXITCODE."
    }
} else {
    Write-Host "[Warn] apksigner.bat not found under $AndroidSdk\build-tools\; skipping verify." -ForegroundColor Yellow
}

$ApkInfo = Get-Item $FinalApk
Write-Host "Build succeeded: $($ApkInfo.FullName) ($([Math]::Round($ApkInfo.Length / 1MB, 2)) MB)" -ForegroundColor Cyan
