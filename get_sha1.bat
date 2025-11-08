@echo off
echo Getting SHA-1 fingerprint for debug keystore...
echo.

REM Try to find the debug keystore in common locations
set "KEYSTORE_PATH="

REM Check if debug keystore exists in user's .android folder
if exist "%USERPROFILE%\.android\debug.keystore" (
    set "KEYSTORE_PATH=%USERPROFILE%\.android\debug.keystore"
    echo Found debug keystore at: %KEYSTORE_PATH%
) else (
    echo Debug keystore not found in %USERPROFILE%\.android\
    echo.
    echo Please run this command manually in Android Studio:
    echo 1. Open Android Studio
    echo 2. Open your project
    echo 3. Go to Gradle tab (right side)
    echo 4. Navigate to: app ^> Tasks ^> android ^> signingReport
    echo 5. Double-click signingReport
    echo 6. Look for SHA1 in the output
    echo.
    pause
    exit /b 1
)

REM Get SHA-1 fingerprint
echo.
echo Getting SHA-1 fingerprint...
keytool -list -v -keystore "%KEYSTORE_PATH%" -alias androiddebugkey -storepass android -keypass android

echo.
echo Copy the SHA1 value above and add it to Firebase Console:
echo 1. Go to https://console.firebase.google.com/
echo 2. Select your project: bantaybaha-a979c
echo 3. Go to Project Settings (gear icon)
echo 4. Scroll down to "Your apps"
echo 5. Find your Android app and click on it
echo 6. Click "Add fingerprint"
echo 7. Paste the SHA1 value
echo 8. Click "Save"
echo.
pause
