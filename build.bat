@echo off
rem ============================================================
rem  build.bat - assemble and link Ghost-Vault from the command line
rem  Output goes to the "build" folder in the repo root.
rem  Usage: double-click it, or run "build.bat" from the repo root.
rem ============================================================
setlocal

rem ---- Find Irvine32 ----
rem 1) the IRVINE_DIR environment variable, if it is set
rem 2) C:\Irvine
rem 3) C:\asmbook-main\asmbook-main\Irvine
set "IRVINE="
if defined IRVINE_DIR (
    if exist "%IRVINE_DIR%\Irvine32.inc" (
        set "IRVINE=%IRVINE_DIR%"
    ) else (
        echo ERROR: IRVINE_DIR is set to "%IRVINE_DIR%" but Irvine32.inc is not there.
        exit /b 1
    )
)
if not defined IRVINE if exist "C:\Irvine\Irvine32.inc" set "IRVINE=C:\Irvine"
if not defined IRVINE if exist "C:\asmbook-main\asmbook-main\Irvine\Irvine32.inc" set "IRVINE=C:\asmbook-main\asmbook-main\Irvine"
if not defined IRVINE (
    echo ERROR: Irvine32 not found. Looked in C:\Irvine and C:\asmbook-main\asmbook-main\Irvine.
    echo Set IRVINE_DIR to the folder that holds Irvine32.inc and Irvine32.lib, for example:
    echo     setx IRVINE_DIR "D:\path\to\Irvine"
    echo Then open a NEW terminal and run build.bat again.
    exit /b 1
)
if not exist "%IRVINE%\Irvine32.lib" (
    echo ERROR: Irvine32.inc found in %IRVINE% but Irvine32.lib is missing there.
    exit /b 1
)
echo Using Irvine32 from %IRVINE%

rem ---- Visual Studio 32-bit setup script ----
set "VCVARS=C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars32.bat"

rem Folder of this script = repo root
set "ROOT=%~dp0"
set "SRC=%ROOT%Ghost Vault\Ghost Vault"
set "OUT=%ROOT%build"
set "EXE=%OUT%\GhostVault.exe"

rem ---- If vcvars32.bat is not at the path above, ask vswhere ----
if not exist "%VCVARS%" (
    for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath`) do (
        set "VCVARS=%%i\VC\Auxiliary\Build\vcvars32.bat"
    )
)
if not exist "%VCVARS%" (
    echo ERROR: vcvars32.bat not found. Edit the VCVARS line in build.bat.
    exit /b 1
)

rem ---- Set up the 32-bit Visual Studio tools (ml.exe, link.exe) ----
call "%VCVARS%" >nul 2>&1
if errorlevel 1 (
    echo ERROR: vcvars32.bat failed.
    exit /b 1
)

if not exist "%OUT%" mkdir "%OUT%"
del /q "%OUT%\*.obj" 2>nul

rem ---- Assemble every .asm file in the project folder ----
rem /c = assemble only, /coff = 32-bit object format, /Zi = debug info
rem /W3 = warnings, /I = where Irvine32.inc and ghost.inc are
for %%f in ("%SRC%\*.asm") do (
    echo Assembling %%~nxf
    ml /nologo /c /coff /Zi /W3 /I "%SRC%" /I "%IRVINE%" /Fo"%OUT%\%%~nf.obj" "%%f"
    if errorlevel 1 (
        echo BUILD FAILED while assembling %%~nxf
        exit /b 1
    )
)

rem ---- Link all .obj files with Irvine32 ----
rem /SUBSYSTEM:CONSOLE = console program (the entry point comes from "END main")
rem /SAFESEH:NO = Irvine32.lib has no safe exception handler table
rem comdlg32 = Open/Save dialogs, shell32 = folder dialog and ShellExecute,
rem ole32 = CoInitialize and CoTaskMemFree (all used by dialogs.asm, menu only)
echo Linking GhostVault.exe
link /nologo /DEBUG /SUBSYSTEM:CONSOLE /SAFESEH:NO /LIBPATH:"%IRVINE%" ^
     /OUT:"%EXE%" "%OUT%\*.obj" Irvine32.lib kernel32.lib user32.lib ^
     comdlg32.lib shell32.lib ole32.lib
if errorlevel 1 (
    echo BUILD FAILED while linking
    exit /b 1
)

echo BUILD OK: %EXE%
exit /b 0
