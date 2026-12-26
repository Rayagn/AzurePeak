@echo off
chcp 65001 >nul
cd /d "%~dp0"
start "" "%~dp0..\tools\godot\Godot_v4.8-stable_win64.exe" --editor --path "%~dp0."
