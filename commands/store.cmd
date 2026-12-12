@echo off
cd /D %~dp0

rem Builds the IDL and C# projects in Release; the folder the store publishes lands in out\store.
set EncyStoreFolder=true
call ..\.stbuild\build.cmd --Target CompileDotnet --Variant Release_x64 --ForceBuild true
set EXIT_CODE=%ERRORLEVEL%

pause

EXIT /B %EXIT_CODE%
