@echo off
REM ============================================================
REM  MAKE.BAT - GoW3 Trainer
REM  Release : MAKE.BAT
REM  Debug   : MAKE.BAT debug
REM ============================================================

if /i "%1"=="debug" goto BUILD_DEBUG

:BUILD_RELEASE
echo [RELEASE] Compilation sans debug...
\masm32\bin\rc /v bones.rc
\masm32\bin\ml.exe /c /coff /Cp /nologo bones.asm
\masm32\bin\link.exe /SUBSYSTEM:WINDOWS /RELEASE /VERSION:4.0 /OPT:REF /OPT:ICF /OUT:trainer.exe bones.obj bones.res
del bones.res
del bones.obj
echo [RELEASE] OK - trainer.exe genere
goto END

:BUILD_DEBUG
echo [DEBUG] Compilation avec traces OutputDebugString...
\masm32\bin\rc /v bones.rc
\masm32\bin\ml.exe /c /coff /Cp /nologo /DDEBUG bones.asm
\masm32\bin\link.exe /SUBSYSTEM:WINDOWS /DEBUG /VERSION:4.0 /OUT:trainer_debug.exe bones.obj bones.res
del bones.res
del bones.obj
echo [DEBUG] OK - trainer_debug.exe genere

:END
pause
