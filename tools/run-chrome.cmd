@echo off
setlocal
cd /d "%~dp0.."
for /f "delims=" %%i in ('node functions\project-id.js') do set "PROJECT_ID=%%i"
if not defined PROJECT_ID (
echo Could not determine the Firebase project ID.
exit /b 1
)
node functions/seed.js || exit /b 1
call flutter run -d chrome --web-port 5180 --dart-define=FIREBASE_PROJECT_ID=%PROJECT_ID%
