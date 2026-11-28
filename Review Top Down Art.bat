@echo off
setlocal
set "REVIEW_GODOT=%GODOT_PATH%"
if "%REVIEW_GODOT%"=="" set "REVIEW_GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%REVIEW_GODOT%" if exist "C:\godot\Godot_v4.7.2-stable_win64.exe" set "REVIEW_GODOT=C:\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%REVIEW_GODOT%" exit /b 1
start "Top Down Art Review" "%REVIEW_GODOT%" --path "%~dp0godot" res://topdown_art_review.tscn
