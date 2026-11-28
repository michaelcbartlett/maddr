@echo off
setlocal
if exist "%~dp0export\comfyui\brute-cop\references\needs-visor-fix.txt" (
  type "%~dp0export\comfyui\brute-cop\references\needs-visor-fix.txt"
  pause
  exit /b 1
)
set "SPRITE_PYTHON=%USERPROFILE%\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%SPRITE_PYTHON%" set "SPRITE_PYTHON=python"
"%SPRITE_PYTHON%" "%~dp0tools\pixelstudio\queue_h3_animations.py" --pack "%~dp0export\comfyui\brute-cop" --state-dir "%~dp0.local\h3-brute-cop-queue" --steps 8 --submit %*
set "BRUTE_RESULT=%ERRORLEVEL%"
pause
exit /b %BRUTE_RESULT%

