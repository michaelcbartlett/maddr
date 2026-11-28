@echo off
setlocal
cd /d "%~dp0"
set "NOIR_PYTHON=%LOCALAPPDATA%\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\.venv\Scripts\python.exe"
if not exist "%NOIR_PYTHON%" (
  echo ComfyUI Python was not found. Run tools/pixelstudio/noir_pipeline.py with Python and Pillow installed.
  exit /b 1
)
if "%~1"=="" (
  "%NOIR_PYTHON%" tools/pixelstudio/noir_pipeline.py inventory
  echo.
  echo No jobs queued. See tools/pixelstudio/README.md for prepare, queue, moge and export commands.
) else (
  "%NOIR_PYTHON%" tools/pixelstudio/noir_pipeline.py %*
)
exit /b %errorlevel%
