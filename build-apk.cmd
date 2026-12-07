@echo off
rem MathMentor AI - build the Android APK.
rem
rem   .\build-apk.cmd https://your-app.vercel.app
rem       RELEASE APK for the hosted backend (HTTPS). Works anywhere: mobile data, any
rem       Wi-Fi. The PC does not need to be on.
rem
rem   .\build-apk.cmd
rem       Test APK for the backend on THIS PC over home Wi-Fi (profile build, plain HTTP).
rem       Needs: same Wi-Fi, router "AP isolation" off, and  .\run-backend.cmd wifi
rem
rem Output: MathMentor-AI.apk in the project folder.

set "PATH=C:\src\flutter\bin;%PATH%"
set "URL=%~1"

if defined URL goto :hosted

set "IP="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "(Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1).IPv4Address.IPAddress"`) do set "IP=%%i"
if not defined IP (
  echo Could not find this PC's Wi-Fi IP. Is Wi-Fi connected?
  exit /b 1
)
set "URL=http://%IP%:8000"
set "MODE=profile"
goto :build

:hosted
if /i not "%URL:~0,8%"=="https://" (
  echo The hosted address must start with https://
  exit /b 1
)
rem Drop a trailing slash: the app appends /api/v1/...
if "%URL:~-1%"=="/" set "URL=%URL:~0,-1%"
set "MODE=release"

:build
echo Backend address built into the APK: %URL%   (%MODE% build)
cd /d "%~dp0mobile"
call flutter build apk --%MODE% --dart-define=API_BASE_URL=%URL% || exit /b 1

copy /y "build\app\outputs\flutter-apk\app-%MODE%.apk" "%~dp0MathMentor-AI.apk" >nul
echo.
echo Done: %~dp0MathMentor-AI.apk
echo Send it to the phone (WhatsApp / Google Drive / USB cable) and install it.
if "%MODE%"=="profile" echo Before using the app:  .\run-backend.cmd wifi   (phone on the same Wi-Fi)
