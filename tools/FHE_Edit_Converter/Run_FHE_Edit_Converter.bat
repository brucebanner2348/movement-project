@echo off
setlocal
if "%~1"=="" (
    echo Drag and drop an EDIT00000000 file onto this .bat, or run:
    echo   Run_FHE_Edit_Converter.bat "C:\path\to\EDIT00000000"
    echo.
    echo No numpy or external packages needed ^(pure Python 3 stdlib^).
    pause
    exit /b 1
)

where py >nul 2>nul
if %errorlevel%==0 (
    py -3 -B -X utf8 "%~dp0convert_edit.py" --edit "%~1" --mode ask
    goto :done
)
where python >nul 2>nul
if %errorlevel%==0 (
    python -B -X utf8 "%~dp0convert_edit.py" --edit "%~1" --mode ask
    goto :done
)
where uv >nul 2>nul
if %errorlevel%==0 (
    uv run --no-project python -B -X utf8 "%~dp0convert_edit.py" --edit "%~1" --mode ask
    goto :done
)
echo Error: Python 3 or uv not found in PATH.
echo Install Python 3 ^(https://www.python.org/downloads/^) or uv ^(https://docs.astral.sh/uv/^).
:done
echo.
pause
