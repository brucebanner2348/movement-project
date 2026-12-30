@echo off
title Movement Project 2.0 - Uninstaller
powershell -ExecutionPolicy Bypass -File "%~dp0Uninstall-Mod.ps1" %*
echo.
pause
