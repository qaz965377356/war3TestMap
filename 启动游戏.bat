@echo off
rem Open the map in KKWE World Editor, then press Ctrl+F9 (Test Map).
rem That is the only verified launch chain: the editor compiles the map
rem and injects the KKWE Lua engine. Raw war3.exe -loadfile does NOT work
rem (the engine is injected by the editor launcher only).
set "PROJECT=%~dp0"
set "EDITOREXE=E:\game\war3\war3chunjing\Warcraft III Frozen Throne\WorldEditKKWE.exe"
if not exist "%EDITOREXE%" (
  echo [ERROR] WorldEditKKWE.exe not found. Open the map via KKWE editor manually.
  pause
  exit /b 1
)
echo [INFO] Opening KKWE World Editor with the project map...
echo [INFO] Press Ctrl+F9 (Test Map) inside the editor to start the game.
start "" "%EDITOREXE%" "%PROJECT%map.w3x"
