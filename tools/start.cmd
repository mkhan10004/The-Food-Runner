@echo off
setlocal
cd /d "%~dp0.."
call flutter pub get || exit /b 1
pushd functions
call npm.cmd ci || exit /b 1
popd
for /f "delims=" %%i in ('node functions\project-id.js') do set "PROJECT_ID=%%i"
if not defined PROJECT_ID (
echo Could not determine the Firebase project ID.
exit /b 1
)
if not exist .local mkdir .local
set "EXPORT_DIR=.local\emulators-%PROJECT_ID%"
if exist "%EXPORT_DIR%\firebase-export-metadata.json" (
call firebase.cmd emulators:start --project "%PROJECT_ID%" --import="%EXPORT_DIR%" --export-on-exit="%EXPORT_DIR%"
) else (
call firebase.cmd emulators:start --project "%PROJECT_ID%" --export-on-exit="%EXPORT_DIR%"
)
