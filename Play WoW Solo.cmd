@echo off
setlocal
set "client=%~dp0"
set "PATH=%LOCALAPPDATA%\Programs\DockerDesktop\resources\bin;%PATH%"
if not exist "%client%Wow.exe" goto failed
findstr /i /r /x /c:"set realmlist 127[.]0[.]0[.]1" "%client%Data\ruRU\realmlist.wtf" >nul
if errorlevel 1 (
  echo Data\ruRU\realmlist.wtf must point to 127.0.0.1.
  goto failed
)
cd /d "%client%AzerothCore-Solo" || goto failed
docker.exe --context desktop-linux info --format "{{.ServerVersion}}" >nul 2>nul
if errorlevel 1 docker.exe desktop start --timeout 120
if errorlevel 1 goto failed
docker.exe --context desktop-linux compose -f docker-compose.yml -f docker-compose.override.yml up -d --no-build --pull never --wait --wait-timeout 240
if errorlevel 1 goto failed
powershell.exe -NoProfile -Command "$until = (Get-Date).AddSeconds(180); do { $ready = $true; foreach ($port in 3724,8085) { $tcp = [Net.Sockets.TcpClient]::new(); try { $tcp.Connect('127.0.0.1',$port) } catch { $ready = $false } finally { $tcp.Dispose() } }; if ($ready) { exit 0 }; Start-Sleep -Seconds 2 } while ((Get-Date) -lt $until); exit 1"
if errorlevel 1 goto failed
if /i "%~1"=="--manual" goto manual
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%client%Start WoW Solo Client.ps1"
if errorlevel 1 goto manual
exit /b

:manual
start "" /D "%client%." "%client%Wow.exe"
exit /b

:failed
echo WoW Solo could not start. Check Docker Desktop and the messages above.
pause
exit /b 1
