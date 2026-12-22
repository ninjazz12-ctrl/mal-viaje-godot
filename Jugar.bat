@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

set "GODOT_EXE="

for /f "delims=" %%I in ('where godot 2^>nul') do (
    if not defined GODOT_EXE set "GODOT_EXE=%%I"
)

if not defined GODOT_EXE if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe" (
    set "GODOT_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe"
)

if not defined GODOT_EXE (
    for /f "delims=" %%I in ('dir /b /s "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine*\Godot_v4*_win64.exe" 2^>nul') do (
        echo %%~nxI | findstr /i "console" >nul || (
            if not defined GODOT_EXE set "GODOT_EXE=%%I"
        )
    )
)

if not defined GODOT_EXE (
    echo.
    echo [ERROR] No se encontro Godot Engine 4 en este equipo.
    echo.
    echo Instalalo en PowerShell con:
    echo     winget install GodotEngine.GodotEngine
    echo.
    echo O descargalo desde: https://godotengine.org/download/windows/
    echo.
    pause
    exit /b 1
)

echo Iniciando Mal Presentimiento: Essel...
start "" "%GODOT_EXE%" --path "%~dp0"
exit /b 0
