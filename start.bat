@echo off
title Joqer - Serveur FiveM
cd /d "%~dp0"

if not exist "server\FXServer.exe" (
    echo [ERREUR] FXServer introuvable dans server\.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "outils\preparer.ps1"
if errorlevel 1 (
    pause
    exit /b 1
)

echo Demarrage du serveur Joqer...
cd server-data
"..\server\FXServer.exe" +set onesync on +set serverProfile default +exec server.cfg

echo.
echo Le serveur s'est arrete.
pause
