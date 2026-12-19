@echo off
setlocal
set PY=C:\Users\Happylilhooman\AppData\Roaming\uv\python\cpython-3.12-windows-x86_64-none\python.exe
if not exist "%PY%" set PY=python

if "%~1"=="" (
    echo Drag and drop your EDIT00000000 onto this .bat file!
    echo Or run: sync_edit_tactics.py --edit PATH --season 2025 --leagues top5
    pause
    exit /b 1
)

set /p SEASON="Enter season start year (e.g. 2025 for 2025/26, 2026 for 2026/27) [2025]: "
if "%SEASON%"=="" set SEASON=2025
set /p LEAGUES="Leagues (top5, euro, all, or eng.1,esp.1,...) [top5]: "
if "%LEAGUES%"=="" set LEAGUES=top5

"%PY%" -B -X utf8 "%~dp0sync_edit_tactics.py" --edit "%~1" --season %SEASON% --leagues %LEAGUES% --export-fhe-db "%~dp0out\fhe_db"
pause
