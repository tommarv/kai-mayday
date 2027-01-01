@echo off
if not exist "%~dp0instaluj.ps1" (
  echo Najprv cely ZIP rozbal ^(pravy klik, Extrahovat vsetko^) a potom spusti Instaluj.cmd.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instaluj.ps1"
pause
