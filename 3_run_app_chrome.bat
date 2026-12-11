@echo off
chcp 65001 >nul
title AI Assistant - Flutter
cd /d "%~dp0my_ai_assistant"
echo Running app in Chrome (backend must be started: 2_start_backend.bat)
call flutter run -d chrome
pause
