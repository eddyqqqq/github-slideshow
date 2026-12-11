@echo off
chcp 65001 >nul
echo Instalez addon-urile pentru Warmane...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Instaleaza.ps1"
echo.
pause
