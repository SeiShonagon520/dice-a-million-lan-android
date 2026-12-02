import os
import shutil

RUNNER_SRC = r'C:\ProgramData\GameMakerStudio2-LTS2026\Cache\runtimes\runtime-2026.0.0.23\android\runner'
BUILD_DIR = r'D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild'
PKG_DOMAIN = 'com'
PKG_COMPANY = 'countlessnights'
PKG_PRODUCT = 'diceamillionlan'
PKG_NAME = f'{PKG_DOMAIN}.{PKG_COMPANY}.{PKG_PRODUCT}'
APP_NAME = 'Dice A Million LAN'

if os.path.exists(BUILD_DIR):
    shutil.rmtree(BUILD_DIR)
os.makedirs(BUILD_DIR, exist_ok=True)

# Copy RootFiles and gradle wrapper
shutil.copytree(os.path.join(RUNNER_SRC, 'RootFiles'), BUILD_DIR, dirs_exist_ok=True)
shutil.copytree(os.path.join(RUNNER_SRC, 'gradle'), BUILD_DIR, dirs_exist_ok=True)

# Copy ProjectFiles into module folder <PKG_NAME>
MOD_DIR = os.path.join(BUILD_DIR, PKG_NAME)
shutil.copytree(os.path.join(RUNNER_SRC, 'ProjectFiles'), MOD_DIR)

# Move Java package directory YYAndroidPackageDomain/YYAndroidPackageCompany/YYAndroidPackageProduct -> com/countlessnights/diceamillionlan
old_pkg_dir = os.path.join(MOD_DIR, 'src', 'main', 'java', 'YYAndroidPackageDomain', 'YYAndroidPackageCompany', 'YYAndroidPackageProduct')
new_pkg_dir = os.path.join(MOD_DIR, 'src', 'main', 'java', PKG_DOMAIN, PKG_COMPANY, PKG_PRODUCT)
os.makedirs(os.path.dirname(new_pkg_dir), exist_ok=True)
shutil.move(old_pkg_dir, new_pkg_dir)
shutil.rmtree(os.path.join(MOD_DIR, 'src', 'main', 'java', 'YYAndroidPackageDomain'))

# Keep arm64-v8a and armeabi-v7a, remove x86_64 unless needed (or keep all; arm64-v8a + armeabi-v7a covers phones)
x86_dir = os.path.join(MOD_DIR, 'src', 'main', 'jniLibs', 'x86_64')
if os.path.exists(x86_dir):
    shutil.rmtree(x86_dir)

# Write local.properties for Android SDK
with open(os.path.join(BUILD_DIR, 'local.properties'), 'w', encoding='utf-8') as f:
    f.write('sdk.dir=C\\:\\\\Users\\\\L\\\\AppData\\\\Local\\\\Android\\\\Sdk\n')

replacements = {
    '${YYAndroidPackageName}': PKG_NAME,
    '${YYAndroidDisplayName}': APP_NAME,
    '${YYAndroidGradleVersion}': '8.10.2',
    '${YYAndroidGradlePluginVersion}': '8.8.0',
    '${YYAndroidCompileSDKVersion}': '35',
    '${YYAndroidTargetSDKVersion}': '35',
    '${YYAndroidMinSDKVersion}': '21',
    '${YYAndroidBuildToolsVersion}': 'buildToolsVersion "35.0.0"',
    '${YYAndroidJavaMaxHeapSize}': '',
    '${YYAndroidGradleMaxHeapSize}': 'org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8',
    '${YYAndroidGradleProperties}': 'android.nonTransitiveRClass=false\nandroid.defaults.buildfeatures.buildconfig=true',
    '${YYAndroidKeyStoreFile}': r'D:/game/DiceAMillion-LAN/tools/android.keystore',
    '${YYAndroidKeyStoreFilePassword}': 'android',
    '${YYAndroidKeyAlias}': 'default_alias',
    '${YYAndroidKeyPassword}': 'android',
    '${YYAndroidProGuardMinifyEnabled}': 'false',
    '${YYAndroidProGuardShrinkResources}': 'false',
    '${YYAndroidBuildTypesRelease}': '',
    '${YYAndroidGradle}': '',
    '${YYAndroidGradleAndroid}': 'compileOptions {\n        sourceCompatibility JavaVersion.VERSION_17\n        targetCompatibility JavaVersion.VERSION_17\n    }',
    '${YYAndroidGradleEnd}': '',
    '${YYAndroidGradleRunnerDependencies}': (
        "implementation 'androidx.appcompat:appcompat:1.7.0'\n"
        "    implementation 'androidx.activity:activity:1.9.3'\n"
        "    implementation 'androidx.core:core:1.13.0'\n"
        "    implementation 'androidx.fragment:fragment:1.5.4'"
    ),
    '${YYAndroidGradleDependencies}': '',
    '${YYAndroidSplits}': '',
    '${YYDynamicAssetDeliveryPacks}': '',
    '${YYAndroidTopLevelGradle}': '',
    '${YYAndroidTopLevelGradleBuildscript}': '',
    '${YYAndroidTopLevelGradleBuildscriptRepositories}': '',
    '${YYAndroidTopLevelGradleBuildscriptDependencies}': '',
    '${YYAndroidTopLevelGradleAllprojects}': '',
    '${YYAndroidTopLevelGradleAllprojectsRepositories}': '',
    '${YYAndroidTopLevelGradleEnd}': '',
    '${YYAndroidSettingGradle}': '',
    '${YYAndroidExtensionIncludes}': '',
    '${YYAndroidMajorVersion}': '1',
    '${YYAndroidMinorVersion}': '1',
    '${YYAndroidBuildVersion}': '12',
    '${YYAndroidVersionCode}': '1010012',
    '${YYAndroidInstallLocation}': 'auto',
    '${YYAndroidManifestAttributes}': '',
    '${YYAndroidManifestPermission}': (
        '<uses-permission android:name="android.permission.INTERNET" />\n'
        '  <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />\n'
        '  <uses-permission android:name="android.permission.ACCESS_WIFI_STATE" />\n'
        '  <uses-permission android:name="android.permission.CHANGE_WIFI_MULTICAST_STATE" />'
    ),
    '${YYAndroidManifestManifestInject}': '',
    '${YYAndroidManifestUsesFeature}': '<uses-feature android:glEsVersion="0x00020000" android:required="true" />',
    '${YYAndroidInjectToApplicationTag}': 'android:extractNativeLibs="true"',
    '${YYAndroidIsGame}': 'android:isGame="true"',
    '${YYAndroidTVBanner}': '',
    '${YYAndroidManifestApplicationAttributes}': '',
    '${YYAndroidManifestActivityAttributes}': 'android:screenOrientation="sensorLandscape"',
    '${YYAndroidExtraCategories}': '',
    '${YYAndroidManifestActivityInject}': '',
    '${YYAndroidManifestServices}': '',
    '${YYAndroidManifestApplicationInject}': '',
    '${YYAndroidManifestActivities}': '',
    '${YYAndroidManifestReceivers}': '',
    '${YYAndroidManifestMetadata}': '',
    '${YYAndroidGoogleLicensingPublicKey}': '',
    '${YYAndroidLayout}': '',
    '${YYAndroidStringValues}': '',
    '${YYAndroidStringValuesInjection}': '',
    '${YYAndroidProguardExtMainClass}': '',
    '${YYAndroidProguard}': '',
}

for dirpath, _, files in os.walk(BUILD_DIR):
    for fn in files:
        if fn.endswith(('.gradle', '.xml', '.java', '.properties', '.pro')):
            p = os.path.join(dirpath, fn)
            txt = open(p, 'r', encoding='utf-8', errors='replace').read()
            new_txt = txt
            for k, v in replacements.items():
                new_txt = new_txt.replace(k, v)
            if new_txt != txt:
                with open(p, 'w', encoding='utf-8', newline='\n') as f:
                    f.write(new_txt)

# Place blank game.droid + options.ini in assets so we produce a valid blank VM APK first
assets_dir = os.path.join(MOD_DIR, 'src', 'main', 'assets')
os.makedirs(assets_dir, exist_ok=True)
shutil.copy2(r'D:\game\DiceAMillion-LAN\tools\EmptyRunner\new_blank.zip', os.path.join(assets_dir, 'game.droid'))
shutil.copy2(r'D:\game\DiceAMillion-LAN\tools\EmptyRunner\options.ini', os.path.join(assets_dir, 'options.ini'))

print('Prepared Gradle runner project at:', BUILD_DIR)
