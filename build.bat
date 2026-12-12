@echo off
rem Postmark Valley build (Windows). Double-click, or: build.bat [all|test|windows|linux|web]
rem This just runs build.ps1 with permission to execute for this one run.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*
pause
