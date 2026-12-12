# Try Thumbprint on this PC: starts the virtual Android phone (if it isn't running), builds the app from this
# folder, installs it, switches the phone to the Thumbprint keyboard and opens the app.
#
#   powershell -ExecutionPolicy Bypass -File android\run.ps1
#
# Expects the tools from the one-time setup in D:\Android (override with ANDROID_TOOLS=<folder>):
#   jdk17\  sdk\  avd\Thumbprint.avd
$ErrorActionPreference = 'Stop'
$tools = if ($env:ANDROID_TOOLS) { $env:ANDROID_TOOLS } else { 'D:\Android' }
$env:JAVA_HOME = "$tools\jdk17"
$env:ANDROID_HOME = "$tools\sdk"
$env:ANDROID_AVD_HOME = "$tools\avd"
$adb = "$tools\sdk\platform-tools\adb.exe"
$pkg = 'com.annyong.tapkeyboard'
Set-Location $PSScriptRoot
if (-not (Test-Path local.properties)) { "sdk.dir=$($tools -replace '\\','/')/sdk" | Out-File -Encoding ascii local.properties }

# 1. The virtual phone.
$running = (& $adb devices) -match '^emulator-\d+\s+device'
if (-not $running) {
    Write-Host 'Starting the virtual phone...'
    Start-Process "$tools\sdk\emulator\emulator.exe" -ArgumentList '-avd', 'Thumbprint', '-no-snapshot-save', '-no-boot-anim'
    $ErrorActionPreference = 'Continue'   # adb complains while the phone boots; that's expected
    & $adb wait-for-device
    while ("$(& $adb shell getprop sys.boot_completed 2>&1)".Trim() -ne '1') { Start-Sleep -Seconds 2 }
    $ErrorActionPreference = 'Stop'
    Write-Host 'The virtual phone is up.'
}

# 2. Build and install the app as it is in this folder.
Write-Host 'Building and installing Thumbprint...'
& .\gradlew.bat installDebug --quiet
if ($LASTEXITCODE -ne 0) { throw 'The build failed (see above).' }

# 3. Use the Thumbprint keyboard, and open the app.
& $adb shell ime enable "$pkg/.TapKeyboardService" | Out-Null
& $adb shell ime set "$pkg/.TapKeyboardService" | Out-Null
& $adb shell am start -n "$pkg/.MainActivity" | Out-Null
Write-Host 'Ready: Thumbprint is open on the virtual phone.'
