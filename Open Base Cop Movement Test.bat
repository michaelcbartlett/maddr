@echo off
setlocal
cd /d "%~dp0"
set "NOIR_GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%NOIR_GODOT%" exit /b 1
"%NOIR_GODOT%" --headless --path "%~dp0godot" --editor --import --quit
if errorlevel 1 exit /b 1
start "Base Cop Movement" "%NOIR_GODOT%" --path "%~dp0godot" res://noir_base_cop_street.tscn
