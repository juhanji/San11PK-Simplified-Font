@echo off
REM San11PK Simplified Chinese Font Patch - installer
REM Chinese messages are printed by San11FontPatch.ps1 (UTF-8 with BOM).
chcp 936 >nul
title San11PK Simplified Font - Install
cd /d "%~dp0"
set GP=
if not "%~1"=="" set GP=-GamePath "%~1"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0San11FontPatch.ps1" -Action install %GP%
exit /b
