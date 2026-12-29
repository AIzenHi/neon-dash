@echo off
rem Neon Dash screenshot runner (SwiftShader Vulkan, 1280x720).
rem Godot lookup: tools\godot\ -> ..\tools\godot\ -> PATH (godot).
rem VK_ICD_FILENAMES is set only when vk_swiftshader_icd.json sits next to the binary.
setlocal
cd /d "%~dp0"

set "GODOT_EXE=%~dp0tools\godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT_EXE%" set "GODOT_EXE=%~dp0..\tools\godot\Godot_v4.8-stable_win64_console.exe"
if exist "%GODOT_EXE%" goto :have_godot
where godot >nul 2>nul
if errorlevel 1 (
  echo Godot 4.8 console runtime not found: put Godot_v4.8-stable_win64_console.exe in tools\godot\ or add godot to PATH.
  exit /b 1
)
set "GODOT_EXE=godot"

:have_godot
set "VK_ICD="
if exist "%~dp0tools\godot\vk_swiftshader_icd.json" set "VK_ICD=%~dp0tools\godot\vk_swiftshader_icd.json"
if not defined VK_ICD if exist "%~dp0..\tools\godot\vk_swiftshader_icd.json" set "VK_ICD=%~dp0..\tools\godot\vk_swiftshader_icd.json"
if defined VK_ICD (
  set "VK_ICD_FILENAMES=%VK_ICD%"
  echo VK_ICD_FILENAMES=%VK_ICD_FILENAMES%
) else (
  echo VK_ICD_FILENAMES not set ^(vk_swiftshader_icd.json not found^)
)

"%GODOT_EXE%" --path . --rendering-driver vulkan --audio-driver Dummy --resolution 1280x720 -- --shots %* > shot_run.log 2>&1
echo EXITCODE=%ERRORLEVEL%
endlocal
