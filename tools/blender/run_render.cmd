@echo off
rem Render the roster lineup sheet and per-hero portraits with Blender (headless, Cycles CPU).
rem Needs blender on PATH (or set BLENDER to the full path of blender.exe).
rem Run from the repository root or from this folder; output goes to tools/blender/lineup.png
rem and ui/portraits/.
setlocal
cd /d "%~dp0"
set "ROOT=%~dp0..\.."
if not defined BLENDER set "BLENDER=blender"
if not exist "%BLENDER%" if /i not "%BLENDER%"=="blender" (
  echo Blender not found: %BLENDER%
  exit /b 1
)
"%BLENDER%" --background --factory-startup --python render_roster.py -- lineup "%ROOT%\assets\heroes" "%~dp0lineup.png" > lineup.log 2>&1
"%BLENDER%" --background --factory-startup --python render_roster.py -- portraits "%ROOT%\assets\heroes" "%ROOT%\ui\portraits" > portraits.log 2>&1
echo DONE > render_done.flag
endlocal
