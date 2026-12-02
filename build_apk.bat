@echo off
chcp 65001 >nul
setlocal
title Dice A Million Android LAN - One-Click APK Builder
cd /d "%~dp0"

echo ========================================================
echo   Dice A Million Android LAN - 一键打包工具
echo ========================================================
echo.
if not "%~1"=="" (
    echo [Info] 使用拖入的游戏目录: %~1
    powershell -ExecutionPolicy Bypass -File "%~dp0build_apk.ps1" -GameDir "%~1"
) else (
    powershell -ExecutionPolicy Bypass -File "%~dp0build_apk.ps1"
)

if %errorlevel% neq 0 (
    echo.
    echo [Error] 打包失败，请查看上方提示信息。
    pause
    exit /b %errorlevel%
)

echo.
echo [Done] APK 已生成在 output\DiceAMillion-LAN-v1.1.0.8.apk
pause
