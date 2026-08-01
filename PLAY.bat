@echo off
setlocal
where godot >nul 2>nul
if not errorlevel 1 (
    godot --path "%~dp0"
    exit /b %errorlevel%
)
echo [ERROR] Godot 4.6+ was not found in PATH.
echo Install Godot 4.6+, then run this file again.
echo You can also open project.godot directly with Godot.
pause
exit /b 1
