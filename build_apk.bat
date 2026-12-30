@echo off
setlocal

set "ROOT=%~dp0"
set "GRADLE_OPTS=-Dorg.gradle.daemon=false"
set "GODOT=D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%ROOT%game"
set "OUT_DIR=%ROOT%build\android"
set "OUT_APK=%OUT_DIR%\driftlight_isles_debug.apk"

if not exist "%GODOT%" (
    echo [ERROR] Godot not found: %GODOT%
    set "EXIT_CODE=1"
    goto :done
)

if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"

echo Building Android Debug APK...
"%GODOT%" --headless --path "%PROJECT%" --export-debug "Android" "%OUT_APK%"
set "EXIT_CODE=%ERRORLEVEL%"

if "%EXIT_CODE%"=="0" (
    if exist "%OUT_APK%" (
        echo.
        echo Build succeeded: %OUT_APK%
    ) else (
        echo.
        echo [ERROR] Export exited 0 but APK not found: %OUT_APK%
        set "EXIT_CODE=1"
    )
) else (
    echo.
    echo [ERROR] Build failed with exit code %EXIT_CODE%
)

:done
if /I not "%~1"=="--no-pause" pause
exit /b %EXIT_CODE%
