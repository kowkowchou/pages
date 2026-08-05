@echo off
title GitHub Pages Deploy Tool
cd /d "%~dp0"

where powershell >nul 2>&1
if errorlevel 1 (
  echo [ERROR] PowerShell was not found on this system.
  pause
  exit /b 1
)

if not exist "deploy-gui.ps1" (
  echo [ERROR] deploy-gui.ps1 is missing from this folder.
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Sta -WindowStyle Hidden -Command "try { Add-Type -AssemblyName PresentationFramework; $src = Get-Content -LiteralPath 'deploy-gui.ps1' -Raw -Encoding UTF8; & ([ScriptBlock]::Create($src)) } catch { [System.Windows.MessageBox]::Show($_.Exception.Message + [Environment]::NewLine + [Environment]::NewLine + $_.InvocationInfo.PositionMessage, 'Deploy Tool - Error') | Out-Null }"

exit /b 0
