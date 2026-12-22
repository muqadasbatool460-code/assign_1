@echo off
setlocal
cd /d "%~dp0"
if not exist pubspec.yaml (
  echo Open the folder containing pubspec.yaml and this launcher.
  exit /b 1
)
if not defined SHOPEASE_FLUTTER set "SHOPEASE_FLUTTER=flutter.bat"
echo Using Flutter: %SHOPEASE_FLUTTER%
call "%SHOPEASE_FLUTTER%" --version
if errorlevel 1 goto failed
rem Only archive the unmodified-purpose generated counter smoke test.
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $p='test/widget_test.dart'; if (Test-Path -LiteralPath $p) { $s=Get-Content -LiteralPath $p -Raw; if ($s.Contains('Counter increments smoke test') -and $s.Contains('pumpWidget(const MyApp())') -and $s.Contains('find.byIcon(Icons.add)')) { $backup='test/widget_test.dart.counter-template.bak'; if (Test-Path -LiteralPath $backup) { throw 'Counter template backup already exists. Archive the generated sample manually.' }; Move-Item -LiteralPath $p -Destination $backup; Write-Host 'Archived generated counter test to test/widget_test.dart.counter-template.bak' } else { Write-Host 'Kept existing widget_test.dart (not the recognized counter template).' } }"
if errorlevel 1 goto failed
call "%SHOPEASE_FLUTTER%" config --enable-web
if errorlevel 1 goto failed
call "%SHOPEASE_FLUTTER%" pub get
if errorlevel 1 goto failed
if /i "%~1"=="--profile" (
  call "%SHOPEASE_FLUTTER%" run -d chrome --profile --web-port=8085 --dart-define=SHOPEASE_MAP_MODE=demo
) else (
  call "%SHOPEASE_FLUTTER%" run -d chrome --web-port=8085 --dart-define=SHOPEASE_MAP_MODE=demo
)
if errorlevel 1 goto failed
exit /b 0
:failed
echo ShopEase could not complete this step. Read the error above.
pause
exit /b 1
