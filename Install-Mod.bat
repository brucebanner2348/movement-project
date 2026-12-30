@echo off
title Movement Project 2.0 - Universal Installer
powershell -ExecutionPolicy Bypass -File "%~dp0Install-Mod.ps1" %*
echo.
pause
