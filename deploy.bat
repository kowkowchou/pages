@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

echo.
echo ============================================
echo   GitHub Pages  -  Deploy
echo ============================================
echo.

where git >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Git is not installed or not in PATH.
  echo         Download it here: https://git-scm.com/download/win
  goto :end
)

if not exist ".git" (
  echo [ERROR] This folder is not a Git repository yet.
  echo         Run setup.bat first.
  goto :end
)

if not exist "docs" (
  echo [ERROR] The docs folder is missing.
  echo         Create it and put your .html files inside.
  goto :end
)

echo [1/4] Rebuilding index page...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0make-index.ps1"
if errorlevel 1 echo       [WARN] Index rebuild failed. Continuing anyway.

echo [2/4] Checking for changes...
git add -A >nul 2>&1
git diff --cached --quiet
if not errorlevel 1 (
  echo.
  echo [INFO] Nothing has changed. Your site is already up to date.
  goto :end
)

echo.
echo       Files about to be published:
git diff --cached --name-only
echo.

set "CONFIRM="
set /p CONFIRM=Publish these to the public web? (Y/N) : 
if /i not "%CONFIRM%"=="Y" (
  git reset >nul 2>&1
  echo Cancelled. Nothing was published.
  goto :end
)

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm'"`) do set "STAMP=%%i"

echo.
echo [3/4] Committing...
git commit -m "Deploy !STAMP!" >nul
if errorlevel 1 (
  echo [ERROR] Commit failed. Check that Git user.name and user.email are set.
  goto :end
)

echo [4/4] Pushing to GitHub...
git push
if errorlevel 1 (
  echo.
  echo [ERROR] Push failed. Check your network connection or sign in again.
  goto :end
)

echo.
echo ============================================
echo   Published.
echo ============================================
for /f "usebackq delims=" %%u in (`git config --get remote.origin.url`) do set "RURL=%%u"
echo   Repo : !RURL!
echo   The site usually goes live within one minute.
echo.

:end
echo.
pause
endlocal
