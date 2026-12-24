@echo off
title Movement Project 1.0 - Christmas Build Uninstaller
powershell -ExecutionPolicy Bypass -File "%~dp0Uninstall-Mod.ps1" %*
echo.
pause
