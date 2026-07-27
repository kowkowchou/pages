@echo off
setlocal
cd /d "%~dp0"

echo.
echo ============================================
echo   GitHub Pages  -  One Time Setup
echo ============================================
echo.

where git >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Git is not installed or not in PATH.
  echo         Download it here: https://git-scm.com/download/win
  goto :end
)

if exist ".git" (
  echo [INFO] This folder is already a Git repository.
  echo        Nothing to do here. Use deploy.bat from now on.
  goto :end
)

echo Enter your GitHub account and repository name.
echo The repository must already exist on github.com and be EMPTY.
echo.

set "GHUSER="
set "GHREPO="
set /p GHUSER=GitHub username : 
set /p GHREPO=Repository name : 

if "%GHUSER%"=="" goto :badinput
if "%GHREPO%"=="" goto :badinput

echo.
echo   Target : https://github.com/%GHUSER%/%GHREPO%
echo.
set "CONFIRM="
set /p CONFIRM=Is this correct? (Y/N) : 
if /i not "%CONFIRM%"=="Y" (
  echo Cancelled. Nothing was changed.
  goto :end
)

if not exist "docs" mkdir "docs"

echo.
echo [1/5] Initializing local repository...
git init >nul 2>&1
git branch -M main >nul 2>&1

echo [2/5] Linking to GitHub...
git remote remove origin >nul 2>&1
git remote add origin https://github.com/%GHUSER%/%GHREPO%.git
if errorlevel 1 (
  echo [ERROR] Could not set the remote.
  goto :end
)

echo [3/5] Building index page...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0make-index.ps1"

echo [4/5] Creating first commit...
git add -A
git commit -m "Initial deploy" >nul
if errorlevel 1 (
  echo [ERROR] Commit failed. Check that Git user.name and user.email are set:
  echo           git config --global user.name  "Your Name"
  echo           git config --global user.email "you@example.com"
  goto :end
)

echo [5/5] Pushing to GitHub...
echo       A browser or credential window may open. Sign in there.
echo.
git push -u origin main
if errorlevel 1 (
  echo.
  echo [ERROR] Push failed.
  echo         Common causes: repository does not exist, name typo,
  echo         or the repository is not empty.
  goto :end
)

echo.
echo ============================================
echo   Local setup finished.
echo ============================================
echo.
echo   ONE LAST STEP - do this on the website:
echo.
echo   1. Open https://github.com/%GHUSER%/%GHREPO%/settings/pages
echo   2. Source        : Deploy from a branch
echo   3. Branch        : main
echo   4. Folder        : /docs        ^<-- important
echo   5. Click Save
echo.
echo   Your site will then be at:
echo   https://%GHUSER%.github.io/%GHREPO%/
echo.
echo   From now on just use deploy.bat.
echo.
goto :end

:badinput
echo.
echo [ERROR] Username and repository name cannot be empty.

:end
echo.
pause
endlocal
