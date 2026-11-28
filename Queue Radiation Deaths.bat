@echo off
setlocal
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\radiation-deaths" --state-dir "%~dp0.local\h3-radiation-deaths-queue" --shots 421,422,423,424,425 --steps 8 --submit %*
if errorlevel 1 goto failed
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\radiation-deaths" --state-dir "%~dp0.local\h3-radiation-deaths-queue" --shots 427 --steps 16 --submit %*
:failed
set "RADIATION_RESULT=%ERRORLEVEL%"
pause
exit /b %RADIATION_RESULT%
