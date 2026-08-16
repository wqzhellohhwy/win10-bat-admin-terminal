@echo off
setlocal
echo [%date% %time%] START user=%USERNAME% >> "%~dp0evidence.txt"
whoami >> "%~dp0evidence.txt"
timeout /t 12 /nobreak >nul
echo [%date% %time%] END >> "%~dp0evidence.txt"
exit /b 0
