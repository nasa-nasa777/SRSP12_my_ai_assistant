@echo off
chcp 65001 >nul
cd /d "%~dp0"
set LOG="%~dp0setup_log.txt"
echo ==== SETUP %date% %time% ==== > %LOG%

echo [1/5] Checking Flutter and Node...
echo ---- flutter --version ---- >> %LOG%
call flutter --version >> %LOG% 2>&1
if errorlevel 1 (
  echo FLUTTER NOT FOUND >> %LOG%
  echo Flutter not found in PATH!
)
echo ---- node --version ---- >> %LOG%
call node --version >> %LOG% 2>&1
if errorlevel 1 echo NODE NOT FOUND >> %LOG%

echo [2/5] Generating Flutter platform folders (android, web, windows)...
cd /d "%~dp0my_ai_assistant"
echo ---- flutter create ---- >> %LOG%
call flutter create . --project-name my_ai_assistant --org kz.uib --platforms=android,web,windows >> %LOG% 2>&1

echo [3/5] Allowing HTTP to local backend on Android...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\patch_manifest.ps1" >> %LOG% 2>&1

echo [4/5] flutter pub get...
echo ---- flutter pub get ---- >> %LOG%
call flutter pub get >> %LOG% 2>&1

echo [5/5] Installing backend packages...
cd /d "%~dp0backend"
echo ---- npm install ---- >> %LOG%
call npm install >> %LOG% 2>&1
if not exist ".env" copy ".env.example" ".env" >nul

echo ==== DONE ==== >> %LOG%
echo.
echo Done. Log: setup_log.txt
echo NEXT: put your OpenAI key into backend\.env (OPENAI_API_KEY=...)
timeout /t 5 >nul
