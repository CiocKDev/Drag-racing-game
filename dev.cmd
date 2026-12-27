@echo off
rem Installa gli strumenti e collega la repo a Roblox Studio (plugin Rojo, pulsante Connect).
cd /d "%~dp0"
set "PATH=%USERPROFILE%\.rokit\bin;%PATH%"
where rokit >nul 2>nul || (echo Manca Rokit: https://github.com/rojo-rbx/rokit/releases & pause & exit /b 1)
rokit install || (pause & exit /b 1)
rojo plugin install || (pause & exit /b 1)
if not exist DragRacingGame.rbxl rojo build default.project.json --output DragRacingGame.rbxl
echo.
echo Apri DragRacingGame.rbxl in Studio, poi Plugins - Rojo - Connect. Lascia aperta questa finestra.
rojo serve default.project.json
pause
