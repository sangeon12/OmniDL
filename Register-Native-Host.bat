@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "PROJECT_FILE=%SCRIPT_DIR%OmniDL-Core\OmniDL-Core.csproj"
set "INSTALL_ROOT=%LOCALAPPDATA%\OmniDL"
set "HOST_DIR=%INSTALL_ROOT%\NativeHost"
set "TOOLS_DIR=%SCRIPT_DIR%OmniDL-Core\tools"
set "MANIFEST_PATH=%INSTALL_ROOT%\com.omnidl.core.json"
set "REGISTRY_KEY=HKCU\Software\Google\Chrome\NativeMessagingHosts\com.omnidl.core"

if not exist "%PROJECT_FILE%" goto missing_project

set /p "OMNIDL_EXTENSION_ID=Chrome extension ID (from chrome://extensions): "
if not defined OMNIDL_EXTENSION_ID goto invalid_extension_id

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "if ($env:OMNIDL_EXTENSION_ID -notmatch '^[a-p]{32}$') { exit 1 }"
if errorlevel 1 goto invalid_extension_id

where.exe dotnet >nul 2>&1
if errorlevel 1 goto missing_dotnet

dotnet --list-sdks | findstr.exe /r /c:"^10\." >nul
if errorlevel 1 goto missing_sdk

set "OS_ARCH=%PROCESSOR_ARCHITECTURE%"
if defined PROCESSOR_ARCHITEW6432 set "OS_ARCH=%PROCESSOR_ARCHITEW6432%"
if /i "%OS_ARCH%"=="AMD64" set "RUNTIME_ID=win-x64"
if /i "%OS_ARCH%"=="ARM64" set "RUNTIME_ID=win-arm64"
if not defined RUNTIME_ID goto unsupported_architecture

if not exist "%INSTALL_ROOT%" mkdir "%INSTALL_ROOT%"
if errorlevel 1 goto error

dotnet publish "%PROJECT_FILE%" --configuration Release --runtime %RUNTIME_ID% --self-contained true --output "%HOST_DIR%"
if errorlevel 1 goto error

if not exist "%HOST_DIR%\OmniDL-Core.exe" goto missing_host

if exist "%TOOLS_DIR%\N_m3u8DL-RE.exe" (
    if not exist "%HOST_DIR%\tools" mkdir "%HOST_DIR%\tools"
    if errorlevel 1 goto error
    copy /y "%TOOLS_DIR%\N_m3u8DL-RE.exe" "%HOST_DIR%\tools\N_m3u8DL-RE.exe" >nul
    if errorlevel 1 goto error
) else (
    echo Warning: N_m3u8DL-RE.exe was not found. M3U8 downloads will be unavailable.
)

set "OMNIDL_HOST_EXECUTABLE=%HOST_DIR%\OmniDL-Core.exe"
set "OMNIDL_MANIFEST_PATH=%MANIFEST_PATH%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
"$manifest = @{ name = 'com.omnidl.core'; description = 'OmniDL-Core native messaging host'; path = $env:OMNIDL_HOST_EXECUTABLE; type = 'stdio'; allowed_origins = @('chrome-extension://' + $env:OMNIDL_EXTENSION_ID + '/') }; ^
$manifest | ConvertTo-Json -Compress | Set-Content -LiteralPath $env:OMNIDL_MANIFEST_PATH -Encoding ASCII"
if errorlevel 1 goto error

reg.exe add "%REGISTRY_KEY%" /ve /t REG_SZ /d "%MANIFEST_PATH%" /f >nul
if errorlevel 1 goto error

echo Native host registered for Chrome.
echo Host: %HOST_DIR%\OmniDL-Core.exe
echo Manifest: %MANIFEST_PATH%
if not defined OMNIDL_INSTALLER_CALL pause
exit /b 0

:missing_project
echo OmniDL-Core.csproj was not found next to this batch file.
goto error

:invalid_extension_id
echo Invalid Chrome extension ID. Enter the 32-character ID containing letters a through p.
goto error

:missing_dotnet
echo .NET SDK 10 is required to build the native host.
goto error

:missing_sdk
echo .NET SDK 10 was not found. Install the SDK and run this batch file again.
goto error

:unsupported_architecture
echo Unsupported Windows architecture: %OS_ARCH%
goto error

:missing_host
echo The native host executable was not created.
goto error

:error
echo Native host registration failed.
if not defined OMNIDL_INSTALLER_CALL pause
exit /b 1
