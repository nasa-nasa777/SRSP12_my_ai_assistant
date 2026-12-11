@echo off
chcp 65001 >nul
cd /d "%~dp0"
set LOG="%~dp0check_log.txt"
echo ==== CHECK %date% %time% ==== > %LOG%
cd /d "%~dp0my_ai_assistant"
echo ---- flutter analyze ---- >> %LOG%
call flutter analyze >> %LOG% 2>&1
echo ---- flutter test ---- >> %LOG%
call flutter test >> %LOG% 2>&1
cd /d "%~dp0backend"
echo ---- npm test ---- >> %LOG%
call npm test >> %LOG% 2>&1
echo ==== DONE ==== >> %LOG%
