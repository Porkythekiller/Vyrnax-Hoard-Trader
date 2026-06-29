@echo off
setlocal
title Install Vyrnax Remade v2.0 for SPT 4.0.13

if not exist "%~dp0Install-Vyrnax-Remade.ps1" (
  echo.
  echo Install-Vyrnax-Remade.ps1 is missing.
  echo.
  echo Extract the whole zip first, then double-click Install-Vyrnax-Remade.cmd
  echo from inside the extracted folder. Do not run it directly from WinRAR,
  echo 7-Zip, or the Windows zip preview.
  echo.
  pause
  exit /b 2
)

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Vyrnax-Remade.ps1"
set "CODE=%ERRORLEVEL%"

echo.
if "%CODE%"=="0" (
  echo Vyrnax Remade v2.0 install finished.
) else (
  echo Installer stopped with error %CODE%.
)
pause
exit /b %CODE%
