"""Exercise real split-screen + online transport, capacity and cross-seat routing.

Default uses authenticated localhost WebSockets. --transport enet runs the same
scenario against ENet; --transport public uses the production Cloudflare invite
and verified installed helper. --transport backup tests the independent relay.
--transport auto exercises normal automatic fallback. The temporary invite is never printed and is
removed on exit. Profiles and markers are unique or confined to ignored QA.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--transport", choices=("websocket", "enet", "public", "backup", "auto"), default="websocket")
parser.add_argument("--smoke", action="store_true", help="Only connect one remote guest to the split host.")
args = parser.parse_args()
engine_candidates = (ROOT / "tools/Godot_v4.6.2-stable_win64_console.exe",
                     ROOT.parent / "godot/tools/Godot_v4.6.2-stable_win64_console.exe")
ENGINE = os.environ.get("GODOT_BIN") or next((str(p) for p in engine_candidates if p.exists()), None) or shutil.which("godot") or shutil.which("godot4")
if not ENGINE:
    raise SystemExit("Set GODOT_BIN to a Godot 4.6.2 executable.")
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM if args.transport == "enet" else socket.SOCK_STREAM) as listener:
    listener.bind(("127.0.0.1", 0))
    port = listener.getsockname()[1]
log_dir = ROOT / f"qa/mixed-{args.transport}"
log_dir.mkdir(parents=True, exist_ok=True)
marker = log_dir / "overflow.done"
invite_file = log_dir / "invite.txt"
marker.unlink(missing_ok=True)
invite_file.unlink(missing_ok=True)
processes: dict[str, subprocess.Popen] = {}
handles = {}
base = [ENGINE, "--headless", "--path", str(ROOT), "--script", "res://tests/test_mixed_websocket.gd", "--", f"--port={port}", f"--transport={args.transport}"]
if args.smoke:
    base.append("--smoke")

def start(role: str) -> None:
    handles[role] = (log_dir / f"{role}.log").open("w", encoding="utf-8")
    command = base + [f"--role={role}"]
    if role == "overflow" and "PUBLIC_STREAMS_FULL" in (log_dir / "host.log").read_text(encoding="utf-8"):
        command.append("--public-streams-full")
    processes[role] = subprocess.Popen(command, stdout=handles[role], stderr=subprocess.STDOUT,
                                     creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)

def wait_marker(value: str, timeout: float = 180) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        text = (log_dir / "host.log").read_text(encoding="utf-8")
        if value in text:
            return
        if processes["host"].poll() is not None:
            raise RuntimeError(f"Host exited before {value}; see {log_dir / 'host.log'}")
        time.sleep(0.2)
    raise TimeoutError(f"Timed out waiting for {value}; see {log_dir / 'host.log'}")

failed = False
try:
    start("host")
    wait_marker("MIXED_HOST_LISTENING", 2290 if args.transport in ("public", "auto") else 240)
    start("A")
    if not args.smoke:
        start("B")
        wait_marker("MIXED_CAPACITY_READY", 180)
        start("overflow")
        overflow_code = processes["overflow"].wait(timeout=55)
        failed |= overflow_code != 0
        marker.write_text("attempted", encoding="utf-8")
        wait_marker("MIXED_REJOIN_READY", 180)
        start("C")
    deadline = time.monotonic() + 180
    for role, process in processes.items():
        code = process.wait(timeout=max(1, deadline - time.monotonic()))
        print(f"{role}: exit {code}")
        failed |= code != 0
    for handle in handles.values():
        handle.flush()
    for role in processes:
        text = (log_dir / f"{role}.log").read_text(encoding="utf-8")
        expected = f"MIXED_{args.transport.upper()}_{role.upper()} failures=0"
        failed |= expected not in text or any(error in text for error in ("SCRIPT ERROR:", "Parse Error:", "FAIL ", "ERROR:"))
        print(f"{role}: {text.count('PASS ')} checks; log {log_dir / (role + '.log')}")
except (RuntimeError, TimeoutError, subprocess.TimeoutExpired) as error:
    print(error, file=sys.stderr)
    failed = True
finally:
    for process in processes.values():
        if process.poll() is None:
            if os.name == "nt":
                # The Godot console wrapper launches the engine as a child. A
                # timed-out public test may also own its relay helper beneath it.
                subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
            else:
                process.kill()
            process.wait()
    for handle in handles.values():
        handle.close()
    marker.unlink(missing_ok=True)
    invite_file.unlink(missing_ok=True)
sys.exit(1 if failed else 0)
