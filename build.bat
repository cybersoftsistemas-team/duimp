@echo off
setlocal enabledelayedexpansion

echo ====================================
echo Compiling Delphi 13 for environment
echo ====================================

REM =====================================
REM Paths
REM =====================================
set "PROJECT_PATH=%~dp0src\client\Siscomex.groupproj"
set "DPROJ_PATH=%~dp0src\client\duimp.dproj"
set VERSION_FILE=C:\actions-runner\_work\duimp\version.txt

REM =====================================
REM Use the workflow version or increment the local counter for a manual build
REM =====================================
if defined DUIMP_RELEASE_VERSION (
    for /f "tokens=1-4 delims=." %%a in ("!DUIMP_RELEASE_VERSION!") do (
        set MAJOR=%%a
        set MINOR=%%b
        set RELEASE=%%c
        set BUILD=%%d
    )
) else (
    if not exist "%VERSION_FILE%" exit /b 1
    for /f "usebackq tokens=1-4 delims=." %%a in ("%VERSION_FILE%") do (
        set MAJOR=%%a
        set MINOR=%%b
        set RELEASE=%%c
        set /a BUILD=%%d+1
    )
)

set NEW_VERSION=!MAJOR!.!MINOR!.!RELEASE!.!BUILD!

REM =====================================
REM Updating duimp project
REM =====================================
echo Updating duimp project to the new version !NEW_VERSION!
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; $project = [IO.File]::ReadAllText($env:DPROJ_PATH); $project = $project -replace '(FileVersion|ProductVersion)=[^;]*;', ('$1=' + $env:NEW_VERSION + ';'); [IO.File]::WriteAllText($env:DPROJ_PATH, $project, [Text.UTF8Encoding]::new($true))"
if errorlevel 1 exit /b 1

REM =====================================
REM Loading variables from Delphi
REM =====================================
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"

REM =====================================
REM Compile the executable
REM =====================================
msbuild.exe "%PROJECT_PATH%" ^
  /t:Build ^
  /p:Config=VCL ^
  /p:Platform=Win32 ^
  /p:VerInfo_MajorVer=!MAJOR! ^
  /p:VerInfo_MinorVer=!MINOR! ^
  /p:VerInfo_Release=!RELEASE! ^
  /p:VerInfo_Build=!BUILD!

if errorlevel 1 (
    echo DELPHI COMPILATION ERROR
    exit /b 1
)

echo ====================================
echo Compilation completed successfully!
echo Release version: !NEW_VERSION!
echo ====================================
exit /b 0
