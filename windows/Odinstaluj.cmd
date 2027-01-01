@echo off
echo Odstrani KAI Mayday, naucenu vzorku hlasu, model aj ulozene diktaty.
echo Najprv zavri okno KAI Mayday.
choice /c AN /m "Odstranit"
if errorlevel 2 exit /b 0
if not defined LOCALAPPDATA exit /b 1
rmdir /s /q "%LOCALAPPDATA%\KAI Mayday"
powershell -NoProfile -Command "foreach ($d in 'Desktop','Programs') { Remove-Item -ErrorAction SilentlyContinue (Join-Path ([Environment]::GetFolderPath($d)) 'KAI Mayday.lnk') }"
if exist "%LOCALAPPDATA%\KAI Mayday" (echo Nieco sa neodstranilo, okno je asi este otvorene.) else (echo Hotovo.)
pause
