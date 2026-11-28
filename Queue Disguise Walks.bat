@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\scientist-disguises" --state-dir "%~dp0.local\h3-scientist-disguises-queue" --shots 371,372,373,374 --steps 8 --submit %*
set "DISGUISE_RESULT=%ERRORLEVEL%"
pause
exit /b %DISGUISE_RESULT%
