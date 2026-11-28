@echo off
setlocal
cd /d "%~dp0"
set "NOIR_COP_VARIANT=detective"
set "NOIR_PYTHON=%LOCALAPPDATA%\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%NOIR_PYTHON%" exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\resume_noir_cop_queue.py --recover
if errorlevel 1 exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\build_noir_base_cop.py --submit
if errorlevel 1 exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\build_noir_detective.py --submit
if errorlevel 1 exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\build_noir_cop_combat.py --actions death-collapse death-poison death-radiation death-fire death-electric --submit
if errorlevel 1 exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\build_noir_cop_shot_deaths.py --guided --submit
if errorlevel 1 exit /b 1
"%NOIR_PYTHON%" tools\pixelstudio\collect_noir_cop.py --wait
