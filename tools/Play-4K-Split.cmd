@echo off
rem Godot's separate rendering thread is experimental. WolfIsland.exe uses safe mode.
start "" "%~dp0WolfIsland.exe" --render-thread separate --disable-vsync
