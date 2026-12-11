@echo off
chcp 65001 >nul
title AI Assistant - Backend
cd /d "%~dp0backend"
if not exist "node_modules" call npm install
if not exist ".env" copy ".env.example" ".env" >nul
echo Starting backend on http://localhost:3000 ...
call npm start
pause
