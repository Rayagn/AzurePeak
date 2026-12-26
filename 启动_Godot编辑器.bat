@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "GODOT=%~dp0..\..\tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%~dp0..\tools\godot\Godot_v4.8-stable_win64.exe"
start "" "%GODOT%" --editor --path "%~dp0."
