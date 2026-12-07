@echo off
rem MathMentor AI - start the FastAPI backend on port 8000
rem Usage (from the project folder):
rem   .\run-backend.cmd         USB phone / this PC only (127.0.0.1)
rem   .\run-backend.cmd wifi    also reachable by phones on the same Wi-Fi (for the APK)
rem Stop with Ctrl+C.

set "HOST=127.0.0.1"
if /i "%~1"=="wifi" set "HOST=0.0.0.0"

cd /d "%~dp0backend"

echo [1/2] Applying database migrations...
uv run alembic upgrade head || goto :error

echo [2/2] Starting backend on %HOST%:8000  (API docs: http://127.0.0.1:8000/docs)
if /i "%HOST%"=="0.0.0.0" echo Wi-Fi mode: phones on the same Wi-Fi can connect.
uv run uvicorn app.main:app --host %HOST% --port 8000 --reload
goto :eof

:error
echo.
echo Backend failed to start. Is PostgreSQL running and backend\.env present?
exit /b 1
