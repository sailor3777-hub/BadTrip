@echo off
if not exist "%~dp0engine\Godot_v4.8-stable_win64.exe" (
	powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0get_engine.ps1"
	if errorlevel 1 (
		pause
		exit /b 1
	)
)
start "" "%~dp0engine\Godot_v4.8-stable_win64.exe" --path "%~dp0game" --windowed --resolution 1120x800 res://server/server.tscn
