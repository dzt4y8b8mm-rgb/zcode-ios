@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

echo ==========================================
echo   ZCode Bridge - phone control for ZCode
echo ==========================================
echo.

where node >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Node.js not found.
    echo         Install Node.js 20 or newer: https://nodejs.org
    pause
    exit /b 1
)

set "TARGET=%~1"
if "%TARGET%"=="" set /p "TARGET=Workspace folder (Enter = this folder): "
if "%TARGET%"=="" set "TARGET=%CD%"
if not exist "%TARGET%" (
    echo [ERROR] Folder not found: %TARGET%
    pause
    exit /b 1
)

if not exist "node_modules\ws" (
    echo [1/2] Installing dependencies...
    call npm install --no-audit --no-fund
    if errorlevel 1 (
        echo [ERROR] npm install failed.
        pause
        exit /b 1
    )
)

echo [2/2] Starting bridge...
echo.
node server.mjs --workspace "%TARGET%" --port 8787
echo.
echo Bridge stopped.
pause
