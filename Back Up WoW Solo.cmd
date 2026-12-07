@echo off
setlocal
set "PATH=%LOCALAPPDATA%\Programs\DockerDesktop\resources\bin;%PATH%"
set "backups=%~dp0WoW-Solo-Backups"
if not exist "%backups%" mkdir "%backups%" || goto failed
cd /d "%~dp0AzerothCore-Solo" || goto failed
for /f %%I in ('powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss-fff"') do set "stamp=%%I"
if not defined stamp goto failed
set "filename=characters-and-accounts-%stamp%.sql"
if exist "%backups%\%filename%.partial" goto failed
docker.exe --context desktop-linux compose -f docker-compose.yml -f docker-compose.override.yml exec -T ac-database sh -c "MYSQL_PWD=$MYSQL_ROOT_PASSWORD exec mysqldump -uroot --no-tablespaces --single-transaction --default-character-set=utf8mb4 --databases acore_auth acore_characters" > "%backups%\%filename%.partial"
if errorlevel 1 goto failed
ren "%backups%\%filename%.partial" "%filename%" || goto failed
echo Backup saved to "%backups%\%filename%".
pause
exit /b

:failed
echo WoW Solo backup failed. Start the server and check the messages above.
pause
exit /b 1
