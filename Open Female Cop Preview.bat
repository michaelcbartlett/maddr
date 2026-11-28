@echo off
setlocal
cd /d "%~dp0"
set "COP_GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%COP_GODOT%" exit /b 1
"%COP_GODOT%" --headless --path "%~dp0godot" --editor --import --quit
if errorlevel 1 exit /b 1
start "Female Cop Preview" "%COP_GODOT%" --path "%~dp0godot" res://noir_female_cop_preview.tscn
