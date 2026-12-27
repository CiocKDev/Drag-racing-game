@echo off
rem Esegue tutti i controlli del progetto.
"%ProgramFiles%\Git\bin\bash.exe" "%~dp0scripts/check.sh"
set RESULT=%ERRORLEVEL%
if not "%1"=="nopause" pause
exit /b %RESULT%
