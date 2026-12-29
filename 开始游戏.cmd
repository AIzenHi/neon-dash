@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
rem 依次查找：本目录 tools\godot\ → 上一级 ..\tools\godot\ → PATH 里的 godot
set "GAME_DIR=%~dp0."
set "GODOT_EXE=%~dp0tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" set "GODOT_EXE=%~dp0..\tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" (
  where godot >nul 2>nul
  if errorlevel 1 (
    echo Godot 4.8 runtime missing: put Godot_v4.8-stable_win64.exe in tools\godot\ or ..\tools\godot\, or add godot to PATH.
    pause
    exit /b 1
  )
  start "" godot --path "%GAME_DIR%" --resolution 1280x720
  exit /b 0
)
echo Starting Neon Dash ...
start "" "%GODOT_EXE%" --path "%GAME_DIR%" --resolution 1280x720
if errorlevel 1 (
  echo.
  echo Vulkan startup failed. Try compatible mode:
  echo   Godot_v4.8-stable_win64.exe --path . --rendering-driver opengl3 --rendering-method gl_compatibility
  pause
)
endlocal
