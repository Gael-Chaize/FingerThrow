@echo off
setlocal
set "GODOT=%~dp0..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Executable Godot introuvable : "%GODOT%"
  pause
  exit /b 1
)
start "FingerThrow" "%GODOT%" --path "%~dp0."

