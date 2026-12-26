@echo off
setlocal
cd /d "%~dp0"
set "GODOT=C:\Users\giam_\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"

if not exist "%GODOT%" (
  echo [ERRORE] Godot non trovato in:
  echo %GODOT%
  pause
  exit /b 1
)

start "" "%GODOT%" --path .
