@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\surge" --state-dir "%~dp0.local\h3-surge-queue" --steps 8 --submit %*
set "SURGE_RESULT=%ERRORLEVEL%"
pause
exit /b %SURGE_RESULT%
