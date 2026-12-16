@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Lid
uv run python -m lid servidor
echo.
pause
