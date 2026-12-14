@echo off
where mingw32-make >nul 2>nul
if %ERRORLEVEL%==0 (
    mingw32-make %*
    exit /b %ERRORLEVEL%
)
where make >nul 2>nul
if %ERRORLEVEL%==0 (
    make %*
    exit /b %ERRORLEVEL%
)
echo [ERROR] No se encontro 'mingw32-make' ni 'make' en el PATH.
echo Instala MSYS2/MinGW-w64 (https://www.msys2.org/) o WinLibs (https://winlibs.com/) y agrega la carpeta bin al PATH.
echo Tambien puedes ejecutar los tests directamente con: powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1
exit /b 1
