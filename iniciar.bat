@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Lid
uv run python -m lid servidor
if errorlevel 1 (
  echo.
  pause
)
