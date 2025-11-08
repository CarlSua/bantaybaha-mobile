@echo off
echo Applying CORS configuration to Firebase Storage bucket...
echo.

REM Check if gsutil is available
where gsutil >nul 2>nul
if %errorlevel% neq 0 (
    echo ERROR: gsutil is not installed or not in PATH
    echo Please install Google Cloud SDK first: https://cloud.google.com/sdk/docs/install
    echo.
    pause
    exit /b 1
)

REM Apply CORS configuration
echo Applying CORS configuration to bantaybaha-a979c.firebasestorage.app...
gsutil cors set cors.json gs://bantaybaha-a979c.firebasestorage.app

if %errorlevel% equ 0 (
    echo.
    echo ✅ CORS configuration applied successfully!
    echo Your Firebase Storage bucket now allows cross-origin requests.
    echo.
) else (
    echo.
    echo ❌ Failed to apply CORS configuration.
    echo Please check your Google Cloud credentials and try again.
    echo.
)

echo Press any key to continue...
pause >nul
