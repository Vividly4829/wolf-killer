"""Reproducible Windows package from Linux or Windows with Godot 4.8.

Usage: python tools/build_windows.py --godot /path/to/godot
Install matching export templates first. Source should be committed before building.
"""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
VERSION = "0.5.10"


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    args = parser.parse_args()
    engine_version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if not engine_version.startswith("4.8.stable"):
        raise SystemExit("This release requires Godot 4.8 stable, got " + engine_version)
    build = ROOT / "build/windows-latest"
    release = ROOT / "releases/windows"
    logs = ROOT / "qa/release"
    for folder in (build, release, logs):
        folder.mkdir(parents=True, exist_ok=True)
    exe = build / "WolfIsland.exe"
    for name, options in (
        ("import", ["--editor", "--import", "--quit"]),
        ("navigation", ["--script", "res://tools/bake_navigation_edges.gd", "--", "--check"]),
        ("export", ["--export-release", "Windows Desktop", str(exe)]),
    ):
        result = subprocess.run(
            [args.godot, "--headless", "--path", str(ROOT), *options],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        (logs / (name + ".log")).write_text(result.stdout, encoding="utf-8")
        if result.returncode or "SCRIPT ERROR:" in result.stdout or "ERROR:" in result.stdout:
            print(result.stdout)
            raise SystemExit(f"Godot {name} failed; see {logs / (name + '.log')}")
        print(f"Godot {name} passed", flush=True)
    if not exe.exists() or exe.read_bytes()[:2] != b"MZ":
        raise SystemExit("Windows export did not produce a PE executable")
    shutil.copy2(ROOT / "tools/GODOT-LICENSE.txt", build / "GODOT-LICENSE.txt")
    shutil.copy2(ROOT / "tools/Play-4K-Split.cmd", build / "Play-4K-Split.cmd")
    credits = build / "asset-credits"
    credits.mkdir(exist_ok=True)
    for notice in sorted((ROOT / "assets").rglob("*.md")):
        shutil.copy2(notice, credits / "_".join(notice.relative_to(ROOT / "assets").parts))
    (build / "PLAY.txt").write_text(
        f"WOLF ISLAND {VERSION} - WINDOWS X64\n\n"
        "Extract this ZIP and run WolfIsland.exe. Godot is not required.\n"
        "Keep asset-credits and GODOT-LICENSE.txt with the game.\n"
        "For high refresh split screen, try Play-4K-Split.cmd. This uses Vulkan and Godot's experimental\n"
        "render thread with V-Sync off and a 150 FPS cap. Use WolfIsland.exe if you see instability.\n"
        "Local split screen supports 2-4 players (P1 keyboard/mouse; others controllers).\n"
        "Internet co-op: HOST INTERNET, then share the invite with JOIN.\n"
        "Split screen + online: choose 2 LOCAL + ONLINE FRIENDS; share P1 pause invite.\n"
        "Up to four players total. P1 keyboard/mouse, P2-P4 separate controllers.\n"
        "If the invite is delayed, a separate relay starts automatically after 8 seconds.\n"
        "P1 can also choose USE BACKUP RELAY to skip Cloudflare entirely.\n"
        "Resume and play while waiting. Copy the complete invite from P1's pause menu.\n"
        "HOST LAN / VPN lets a friend on your private network join by IP (UDP 27896).\n"
        "Cloudflare downloads a verified helper on first use and allows 30 minutes for DNS.\n"
        "Progress is in %APPDATA%\\Wolf Island, outside this folder.\n"
        "New runs clear powers. Credits reset only after beating level 30. Death removes half of total power stacks.\n"
        "Teammate rescue restores all weapons and ammo for free. Otherwise you lose half your weapons. Your starter is protected.\nOnly the killer earns a mob bounty. Mission bonuses are shared.\n"
        f"Install version {VERSION} on every PC for compatible multiplayer updates.\n"
        "This build is unsigned. Source: https://github.com/Vividly4829/wolf-killer\n",
        encoding="utf-8",
    )
    archive = release / "WolfIsland-Windows-x64.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as package:
        for path in sorted(build.rglob("*")):
            if path.is_file():
                package.write(path, path.relative_to(build).as_posix())
    with zipfile.ZipFile(archive) as package:
        if package.testzip() is not None:
            raise SystemExit("Archive CRC validation failed")
    manifest = {
        "name": "Wolf Island", "version": VERSION, "platform": "Windows x86_64",
        "engine": "Godot 4.8 stable",
        "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "built_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "archive": archive.name, "archive_bytes": archive.stat().st_size,
        "archive_sha256": sha256(archive),
        "executable": exe.name, "executable_bytes": exe.stat().st_size,
        "executable_sha256": sha256(exe),
    }
    (release / "build.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
