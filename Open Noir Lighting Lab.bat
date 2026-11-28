@echo off
setlocal
cd /d "%~dp0"
set "NOIR_GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%NOIR_GODOT%" (
  echo Godot was not found at %NOIR_GODOT%
  exit /b 1
)
start "Noir Lighting Lab" "%NOIR_GODOT%" --path "%~dp0godot" res://noir_light_lab.tscn
