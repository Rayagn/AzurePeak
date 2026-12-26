@echo off
chcp 65001 >nul
echo ============================================================
echo   AZURE PEAK — 交互式版本迭代与发版向导 (SemVer)
echo ============================================================
echo.
set /p BUMP="请选择升级类型 [patch(修复) / minor(新功能) / major(大版本)] (默认 patch): "
if "%BUMP%"=="" set BUMP=patch
set /p NOTES="请输入本次更新日志说明 (将写入 CHANGELOG.md): "
if "%NOTES%"=="" set NOTES=常规功能迭代与体验优化
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0release_version.ps1" -Bump %BUMP% -Notes "%NOTES%" -CommitAndTag
echo.
pause
