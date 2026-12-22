@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

set "GODOT_CLI="

for /f "delims=" %%I in ('where godot_console 2^>nul') do (
    if not defined GODOT_CLI set "GODOT_CLI=%%I"
)

if not defined GODOT_CLI if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\godot_console.exe" (
    set "GODOT_CLI=%LOCALAPPDATA%\Microsoft\WinGet\Links\godot_console.exe"
)

if not defined GODOT_CLI (
    for /f "delims=" %%I in ('where godot 2^>nul') do (
        if not defined GODOT_CLI set "GODOT_CLI=%%I"
    )
)

if not defined GODOT_CLI (
    echo [ERROR] No se encontro Godot Engine 4. Instalalo con:
    echo     winget install GodotEngine.GodotEngine
    pause
    exit /b 1
)

echo Ejecutando verificacion automatica (tests/verify_scenes.gd)...
echo.
"%GODOT_CLI%" --headless --path "%~dp0" --script res://tests/verify_scenes.gd
echo.
if %errorlevel% equ 0 (
    echo [OK] Todas las pruebas pasaron correctamente.
) else (
    echo [ERROR] La verificacion fallo con codigo %errorlevel%.
)
pause
exit /b %errorlevel%
