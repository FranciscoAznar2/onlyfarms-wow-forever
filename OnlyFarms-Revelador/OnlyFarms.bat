@echo off
rem Abre el revelador de fotos y crea su acceso en el escritorio.
if not exist "%~dp0Revelador.ps1" (echo Extrae primero el zip completo en una carpeta. & pause & exit /b)
start "OnlyFarms" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Revelador.ps1"
