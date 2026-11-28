@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\pursuer-drone" --state-dir "%~dp0.local\h3-pursuer-drone-queue" --steps 8 --submit %*
set "COP_RESULT=%ERRORLEVEL%"
pause
exit /b %COP_RESULT%
