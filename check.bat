@echo off
rem HappyVerse kontrolu: HVApiServer (servis + yonetici), HVDesktop ve HVTests derlenir, DUnitX testleri calisir.
rem Cikis kodu: 0 = hepsi gecti, 1 = derleme ya da test hatasi, 2 = baska bir check.bat calisiyor.
rem Ciktilar Win64\Check altina gider: calisan servis/exe'ler, IDE ciktilari ve *.res dosyalari degismez.
rem Ek parametreler test exe'sine gider. HV_TEST_* degiskenleri icin HVTests\README.md dosyasina bakin.
setlocal
cd /d "%~dp0"
set "OUT=%~dp0Win64\Check"
if not exist "%OUT%" mkdir "%OUT%" || exit /b 1

rem Kilit: ayni klasore iki derleme birden yazmasin.
set CHECK_RAN=
set RESULT=1
2>nul (9>"%OUT%\check.lock" call :locked %*)
if not defined CHECK_RAN (
  echo CHECK BUSY: baska bir check.bat calisiyor.
  exit /b 2
)
if "%RESULT%"=="0" (echo CHECK PASSED) else (echo CHECK FAILED)
exit /b %RESULT%

:locked
set CHECK_RAN=1
call :main %* 2>&1
exit /b

:main
rem Delphi 12 (23.0): uygulamalar IDE'de bununla derleniyor; FlexCel'in Delphi 13 birimleri kurulu degil.
if not defined BDS_RSVARS set "BDS_RSVARS=C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat"
if not exist "%BDS_RSVARS%" (
  echo Delphi bulunamadi: "%BDS_RSVARS%"
  exit /b
)
call "%BDS_RSVARS%"

rem Eski exe ile test calismasin.
if exist "%OUT%\HVTests\HVTests.exe" del /q "%OUT%\HVTests\HVTests.exe"
if exist "%OUT%\HVTests\HVTests.exe" (
  echo Eski HVTests.exe silinemedi.
  exit /b
)

echo === Derleme (gunluk: Win64\Check\build.log)
msbuild check.proj /p:CheckOut="%OUT%" /m:4 /nr:false /nologo /v:minimal /clp:ErrorsOnly /fl "/flp:logfile=%OUT%\build.log;verbosity=normal;encoding=UTF-8"
if errorlevel 1 (
  echo DERLEME HATASI
  exit /b
)
if not exist "%OUT%\HVTests\HVTests.exe" (
  echo HVTests.exe olusmadi.
  exit /b
)

echo === Testler (gunluk: Win64\Check\tests.log)
"%OUT%\HVTests\HVTests.exe" --exit:Continue "--xmlfile:%OUT%\HVTests-results.xml" %* >"%OUT%\tests.log"
set TESTS_RC=%ERRORLEVEL%
rem HV_TEST_* ayari olmadigi icin atlananlari DUnitX "Passed" sayar; burada ayrica sayilir.
set SKIPPED=0
for /f %%N in ('findstr /r /c:"Success : .* tests skipped\." "%OUT%\tests.log" ^| "%SystemRoot%\System32\find.exe" /c /v ""') do set SKIPPED=%%N
if not "%TESTS_RC%"=="0" goto testsfailed
findstr /b /c:"Tests " "%OUT%\tests.log"
call :skipped
set RESULT=0
exit /b

:skipped
if not "%SKIPPED%"=="0" echo ATLANDI: %SKIPPED% test calismadi, "Tests Passed" sayisina dahil. HV_TEST_* ayari yok.
exit /b

:testsfailed
rem Yalnizca ozet ve basarisiz testler; ozet yoksa (exe coktu) gunlugun tamami.
set SUMMARY=
for /f "delims=:" %%N in ('findstr /n /b /c:"Tests Found" "%OUT%\tests.log"') do set /a SUMMARY=%%N-1
if defined SUMMARY ("%SystemRoot%\System32\more.com" +%SUMMARY% "%OUT%\tests.log") else (type "%OUT%\tests.log")
call :skipped
echo TEST HATASI
exit /b
