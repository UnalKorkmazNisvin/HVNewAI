@echo off
rem HappyVerse birim testleri: derler, calistirir, istenirse SQL kabul testlerini de calistirir.
rem   RunTests.bat                        - yalnizca birim + sozlesme testleri (veritabani gerekmez)
rem   set HV_TEST_DB=Server=.;Database=HAPPYCORES;OSAuthent=Yes   - Delphi entegrasyon testleri acilir
rem   set HV_TEST_SQL_SERVER=.            - Sql\T*.sql kabul testleri sqlcmd ile calisir
rem Ek parametreler test exe'sine gider, or.: RunTests.bat --exclude:Integration
setlocal
set BDS_RSVARS=C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat
call "%BDS_RSVARS%" || exit /b 1
cd /d "%~dp0"

rem TMS (XData, Sparkle, Bcl, Aurelius ...) birimleri: komut satiri derlemesinde IDE kitaplik yolu okunmazsa
rem depo kokundeki _tms klasorunden (TMS Smart Setup, Delphi 13 = d13) alinir. IDE ile derlemede etkisi yoktur.
set TMS_DCU=
if exist "..\_tms\Products" (
  for /d %%P in ("%~dp0..\_tms\Products\*") do (
    if exist "%%~fP\packages\d13\Win64\Debug" call set "TMS_DCU=%%TMS_DCU%%;%%~fP\packages\d13\Win64\Debug"
  )
)
if defined TMS_DCU set "DCC_UnitSearchPath=%TMS_DCU:~1%"

msbuild HVTests.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal /nologo || exit /b 1

Win64\Debug\HVTests.exe --exit:Continue --xmlfile:Win64\Debug\HVTests-results.xml %*
set RESULT=%ERRORLEVEL%

if defined HV_TEST_SQL_SERVER (
  for %%F in (Sql\T*.sql) do (
    echo === %%F
    sqlcmd -S "%HV_TEST_SQL_SERVER%" -d HAPPYCORES -E -b -i "%%F" || set RESULT=1
  )
)

if "%RESULT%"=="0" (echo ALL TESTS PASSED) else (echo TESTS FAILED)
exit /b %RESULT%
