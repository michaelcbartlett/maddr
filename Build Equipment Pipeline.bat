@echo off
setlocal
cd /d "%~dp0"
python tools/pixelstudio/noir_equipment_pipeline.py prepare
if errorlevel 1 exit /b 1
python tools/pixelstudio/noir_equipment_pipeline.py queue --limit 9
