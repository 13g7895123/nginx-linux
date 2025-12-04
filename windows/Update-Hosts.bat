@echo off
REM WSL Hosts Update Tool - Windows Batch File
REM This file should be executed from within WSL path (\\wsl$\Ubuntu\...)
REM Requires administrator privileges

echo.
echo =====================================================
echo WSL Hosts Auto Update Tool
echo =====================================================
echo.

REM Check administrator privileges
net session >nul 2>&1
if %errorLevel% == 0 (
    echo [OK] Administrator privileges acquired
    echo.
) else (
    echo [ERROR] This script requires administrator privileges
    echo.
    echo Please right-click this file and select "Run as administrator"
    echo.
    pause
    exit /b 1
)

REM Define the full WSL path to the PowerShell script
set "PS1_PATH=\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1"

REM Check if the PowerShell script exists
if not exist "%PS1_PATH%" (
    echo [ERROR] PowerShell script not found at:
    echo %PS1_PATH%
    echo.
    echo Please make sure:
    echo 1. WSL is running
    echo 2. The file exists in the correct location
    echo.
    pause
    exit /b 1
)

REM Execute PowerShell script
echo Running update...
echo.

powershell.exe -ExecutionPolicy Bypass -File "%PS1_PATH%"

if %errorLevel% == 0 (
    echo.
    echo [OK] Update completed successfully
) else (
    echo.
    echo [ERROR] Update failed with error code: %errorLevel%
)

echo.
echo =====================================================
echo.
pause
