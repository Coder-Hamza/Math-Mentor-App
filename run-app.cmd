@echo off
rem MathMentor AI - run the Flutter app on the Android phone connected by USB.
rem Start the backend first (.\run-backend.cmd in another terminal).
rem Usage (from the project folder):  .\run-app.cmd
rem While running: r = hot reload, R = hot restart, q = quit.

set "PATH=C:\src\flutter\bin;C:\Android\Sdk\platform-tools;%PATH%"

set "DEVICE="
for /f "skip=1 tokens=1,2" %%a in ('adb devices') do (
  if "%%b"=="device" if not defined DEVICE set "DEVICE=%%a"
)
if not defined DEVICE (
  echo No phone found. Connect it by USB, enable USB debugging and accept the prompt.
  exit /b 1
)

echo Phone: %DEVICE%
rem Phone's 127.0.0.1:8000 -> this PC's backend.
adb -s %DEVICE% reverse tcp:8000 tcp:8000 || exit /b 1

cd /d "%~dp0mobile"
flutter run -d %DEVICE% --dart-define=API_TARGET=usb
