@echo off
rem Chromatic AidKit flasher: double-click to flash. Options are passed on to
rem flash.ps1, e.g.  flash.bat -McuOnly -Port COM5
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0flash.ps1" %*
