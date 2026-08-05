@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"
title Restore Deleted Page

set "TARGET=docs/ai-terms-horse-metaphor.html"
set "LOG=%~dp0restore-log.txt"

> "%LOG%" echo === Restore log ===
>>"%LOG%" echo Target: %TARGET%
>>"%LOG%" echo.

where git >nul 2>&1
if errorlevel 1 (
  >>"%LOG%" echo [ERROR] git not found in PATH
  goto :end
)

if not exist ".git" (
  >>"%LOG%" echo [ERROR] not a git repository
  goto :end
)

if exist "%TARGET%" (
  >>"%LOG%" echo [OK] file already exists, nothing to do
  goto :end
)

>>"%LOG%" echo --- git status --porcelain ---
git status --porcelain >>"%LOG%" 2>&1

>>"%LOG%" echo.
>>"%LOG%" echo --- git log --oneline -10 ---
git log --oneline -10 >>"%LOG%" 2>&1

>>"%LOG%" echo.
>>"%LOG%" echo --- files tracked in HEAD under docs/ ---
git ls-tree --name-only -r HEAD -- docs >>"%LOG%" 2>&1

>>"%LOG%" echo.
>>"%LOG%" echo --- STEP 1: try checkout from HEAD ---
git cat-file -e "HEAD:%TARGET%" >>"%LOG%" 2>&1
if not errorlevel 1 (
  >>"%LOG%" echo File found in HEAD. Restoring...
  git checkout HEAD -- "%TARGET%" >>"%LOG%" 2>&1
  goto :verify
)

>>"%LOG%" echo Not present in HEAD.
>>"%LOG%" echo.
>>"%LOG%" echo --- STEP 2: find last commit that contained it ---
set "SHA="
for /f "usebackq delims=" %%i in (`git rev-list -n 1 HEAD -- "%TARGET%" 2^>nul`) do set "SHA=%%i"

if "!SHA!"=="" (
  >>"%LOG%" echo [ERROR] file never appears in the history of this branch
  >>"%LOG%" echo.
  >>"%LOG%" echo --- searching all refs ---
  git log --all --oneline --diff-filter=D --name-only >>"%LOG%" 2>&1
  goto :end
)

>>"%LOG%" echo Last commit touching it: !SHA!
>>"%LOG%" echo Trying parent commit !SHA!~1 ...
git checkout !SHA!~1 -- "%TARGET%" >>"%LOG%" 2>&1
if exist "%TARGET%" goto :verify

>>"%LOG%" echo Parent failed. Trying the commit itself...
git checkout !SHA! -- "%TARGET%" >>"%LOG%" 2>&1

:verify
>>"%LOG%" echo.
if exist "%TARGET%" (
  >>"%LOG%" echo [SUCCESS] File restored to the docs folder.
) else (
  >>"%LOG%" echo [FAILED] File was not restored.
)

:end
>>"%LOG%" echo.
>>"%LOG%" echo === end ===
endlocal
exit /b 0
