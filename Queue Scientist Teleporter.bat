@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\scientist-teleporter" --state-dir "%~dp0.local\h3-scientist-teleporter-queue" --steps 8 --submit %*
set "TELEPORT_RESULT=%ERRORLEVEL%"
pause
exit /b %TELEPORT_RESULT%
