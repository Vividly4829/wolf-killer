@echo off
rem Godot's separate rendering thread is experimental. WolfIsland.exe uses safe mode.
start "" "%~dp0WolfIsland.exe" --rendering-method mobile --rendering-driver vulkan --render-thread separate --disable-vsync --max-fps 150
