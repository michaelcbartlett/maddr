@echo off
setlocal
cd /d "%~dp0"
rem Defaults to ONE pilot. Use --shots and --limit to select an intentional batch.
python tools/pixelstudio/noir_equipment_pipeline.py queue --submit %*
