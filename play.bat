@echo off
rem Launch Mad Villain (Godot port). Double-click, or run from a terminal.
rem   play.bat          -> play the game
rem   play.bat editor   -> open the project in the Godot editor
rem   play.bat full     -> play the full 20-wave game
rem   play.bat grapple  -> jump straight into wave 1 with the Shock Grapple (try-out; doesn't save unlocks)
rem   play.bat clay     -> play with the finished claymation enemy sets (cop, detective)
rem   play.bat isotope  -> preview the CDC isotope heist (no save)
rem   play.bat elevator -> preview the freight elevator finale (no save)
rem   play.bat prison   -> preview the prison breakout (no save)
rem Godot is looked up in GODOT_PATH first, then the usual Tools folder.
setlocal
set "GODOT=%GODOT_PATH%"
if "%GODOT%"=="" set "GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe"
if not defined GODOT_PATH if not exist "%GODOT%" if exist "C:\godot\Godot_v4.7.2-stable_win64.exe" set "GODOT=C:\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot not found at "%GODOT%". Set GODOT_PATH to your Godot 4.7 mono exe.
  pause
  exit /b 1
)
if /i "%~1"=="editor" (
  start "" "%GODOT%" --path "%~dp0godot" --editor
) else if /i "%~1"=="full" (
  start "" "%GODOT%" --path "%~dp0godot" -- --full-game
) else if /i "%~1"=="clay" (
  start "" "%GODOT%" --path "%~dp0godot" -- --clay
) else if /i "%~1"=="grapple" (
  start "" "%GODOT%" --path "%~dp0godot" -- --wave 1 --ammo hook
) else if /i "%~1"=="isotope" (
  start "" "%GODOT%" --path "%~dp0godot" -- --wave 19 --difficulty 1 --arena-run --full-game
) else if /i "%~1"=="elevator" (
  start "" "%GODOT%" --path "%~dp0godot" -- --wave 20 --difficulty 1 --arena-run --full-game
) else if /i "%~1"=="prison" (
  start "" "%GODOT%" --path "%~dp0godot" -- --wave 20 --difficulty 2 --arena-run --full-game
) else (
  start "" "%GODOT%" --path "%~dp0godot"
)
