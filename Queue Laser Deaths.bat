@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\laser-deaths" --state-dir "%~dp0.local\h3-laser-deaths-queue" --shots 994 --steps 16 --submit %*
set "LASER_RESULT=%ERRORLEVEL%"
pause
exit /b %LASER_RESULT%
