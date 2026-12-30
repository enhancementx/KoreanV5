@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title KoreanV5 GitHub Uploader

echo.
echo  =============================================
echo       KoreanV5 - GitHub Repository Uploader
echo  Repository: https://github.com/enhancementx/KoreanV5
echo  =============================================
echo.

where git >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Git is not installed or not in PATH.
    echo Install Git for Windows, then run this file again.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0make_manifest.ps1"
if errorlevel 1 (
    echo [ERROR] Could not generate manifest.json.
    pause
    exit /b 1
)

if not exist ".git" (
    git init
    if errorlevel 1 goto :git_error
)

git branch -M main
if errorlevel 1 goto :git_error

git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin https://github.com/enhancementx/KoreanV5.git
) else (
    git remote set-url origin https://github.com/enhancementx/KoreanV5.git
)
if errorlevel 1 goto :git_error

rem Use GitHub CLI credentials when available. Otherwise Git Credential Manager can authenticate.
where gh >nul 2>nul
if not errorlevel 1 (
    gh auth setup-git >nul 2>nul
)

git add -A
if errorlevel 1 goto :git_error

git diff --cached --quiet
if errorlevel 1 (
    git commit -m "Sync KoreanV5 from upload.bat"
    if errorlevel 1 goto :git_error
) else (
    echo No tracked file changes to commit.
)

echo.
echo Checking the remote repository...
git ls-remote --exit-code --heads origin main >nul 2>nul
if not errorlevel 1 (
    git fetch origin main
    if errorlevel 1 goto :git_error
    git merge --allow-unrelated-histories -X ours --no-edit origin/main
    if errorlevel 1 (
        echo [ERROR] Could not merge origin/main. Resolve the conflict, then run upload.bat again.
        pause
        exit /b 1
    )
)

git push -u origin main
if errorlevel 1 goto :git_error

echo.
echo [SUCCESS] KoreanV5 was uploaded to:
echo https://github.com/enhancementx/KoreanV5
 echo.
echo IMPORTANT: the repository must be PUBLIC for the game loader to download raw files.
echo The uploader does not change your GitHub repository visibility.
echo.
pause
exit /b 0

:git_error
echo.
echo [ERROR] Upload failed. Check your GitHub sign-in, repository access, and Git output above.
echo The repository must already exist at enhancementx/KoreanV5.
echo You can authenticate with: gh auth login
pause
exit /b 1
