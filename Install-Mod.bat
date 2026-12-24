@echo off
title Movement Project 1.0 - Christmas Build Installer
powershell -ExecutionPolicy Bypass -File "%~dp0Install-Mod.ps1" %*
echo.
pause
