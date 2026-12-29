# Launches the local Android 14 (API 34, x86_64 + libndk_translation for ARM64 APKs) emulator in C:\Dev\Android,
# waits for boot, optionally installs an APK, and launches it with adb logcat.
param(
  [string]$Avd = 'ro3',
  [string]$Apk,
  [string]$Package = 'com.ro3emu.client',
  [switch]$Headless,
  [switch]$E2E
)
$ErrorActionPreference = 'Continue'
$env:ANDROID_HOME = 'C:\Dev\Android\sdk'
$env:ANDROID_AVD_HOME = 'C:\Dev\Android\avd'
$emu = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'

& $adb start-server 2>&1 | Out-Null
$running = & $adb devices 2>&1 | Select-String 'emulator-\d+\s+device'
if (-not $running) {
  $emuArgs = @('-avd', $Avd, '-no-snapshot-load', '-gpu', 'host', '-feature', '-Vulkan', '-dns-server', '1.1.1.1,8.8.8.8', '-no-metrics')
  if ($Headless) { $emuArgs += '-no-window', '-no-audio' }
  Write-Host "== Starting Android Emulator ($Avd)..."
  Start-Process -FilePath $emu -ArgumentList $emuArgs
  & $adb wait-for-device
  while ((& $adb shell getprop sys.boot_completed 2>&1 | Out-String).Trim() -ne '1') {
    Start-Sleep -Seconds 2
  }
  Write-Host "== Emulator booted!"
} else {
  Write-Host "== Emulator already running: $($running.Line)"
}

if ($Apk) {
  if (-not (Test-Path $Apk)) { throw "APK not found: $Apk" }
  Write-Host "== Installing $Apk..."
  & $adb install -r $Apk 2>&1
  if ($LASTEXITCODE) {
    Write-Host "== Signature mismatch; reinstalling cleanly..."
    & $adb uninstall $Package 2>&1 | Out-Null
    & $adb install -r $Apk
    if ($LASTEXITCODE) { throw "adb install failed" }
  }
}

if ($E2E) {
  & $adb logcat -c
  & $adb shell am start -n "$Package/com.ro3emu.launcher.LauncherActivity" --ez e2eAuto true
  Start-Sleep -Seconds 4
  & $adb logcat -d -s Ro3E2E
} elseif ($Apk) {
  Write-Host "== Launching $Package..."
  & $adb logcat -c
  & $adb shell monkey -p $Package -c android.intent.category.LAUNCHER 1 2>&1 | Out-Null
  Write-Host "Tip: view logs with: & '$adb' logcat -s Unity Ro3E2E fsni AndroidRuntime:E"
}
