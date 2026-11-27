@echo off
rem Compile parafreefall.dll (x64, MSVC, CRT dynamique /MD comme DCS)
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
cl /nologo /O2 /MD /EHa /W3 /LD parafreefall.cpp /Fe:parafreefall.dll /link /NOLOGO || exit /b 1
echo BUILD_OK
