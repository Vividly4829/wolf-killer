"""Run Wolf Island's gringe_horseman regression through two real ENet processes."""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
BUNDLED = ROOT / "tools/Godot_v4.6.2-stable_win64_console.exe"
ENGINE = os.environ.get("GODOT_BIN") or (str(BUNDLED) if BUNDLED.exists() else None) or shutil.which("godot") or shutil.which("godot4")
if not ENGINE:
    raise SystemExit("Install Godot 4.6.2 and set GODOT_BIN or add godot/godot4 to PATH.")

with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
    probe.bind(("127.0.0.1", 0))
    port = probe.getsockname()[1]

log_dir = ROOT / "qa/gringe_horseman-network"
log_dir.mkdir(parents=True, exist_ok=True)
processes: dict[str, subprocess.Popen] = {}
logs = {}
base = [ENGINE, "--headless", "--path", str(ROOT), "--script", "res://tests/test_gringe_horseman_network.gd", "--", f"--port={port}"]
failed = False
try:
    for label in ("host", "client"):
        logs[label] = (log_dir / f"{label}.log").open("w", encoding="utf-8")
        args = base + (["--host"] if label == "host" else [])
        processes[label] = subprocess.Popen(args, stdout=logs[label], stderr=subprocess.STDOUT,
                                             creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
        if label == "host":
            deadline = time.monotonic() + 180
            while time.monotonic() < deadline:
                output = (log_dir / "host.log").read_text(encoding="utf-8", errors="replace")
                if "SCRIPT ERROR:" in output or "Parse Error:" in output:
                    raise RuntimeError("Host script failed; see qa/gringe_horseman-network/host.log")
                if "GRINGE_HORSEMAN_NETWORK_HOST_LISTENING" in output:
                    break
                if processes[label].poll() is not None:
                    raise RuntimeError("Host exited before listening; see qa/gringe_horseman-network/host.log")
                time.sleep(0.2)
            else:
                raise TimeoutError("Host did not start listening within 180 seconds")
    deadline = time.monotonic() + 240
    while any(process.poll() is None for process in processes.values()):
        if time.monotonic() > deadline:
            raise TimeoutError("Gringe and Horseman ENet regression exceeded 240 seconds")
        for label, process in processes.items():
            output = (log_dir / f"{label}.log").read_text(encoding="utf-8", errors="replace")
            if "SCRIPT ERROR:" in output or "Parse Error:" in output or "FAIL " in output:
                raise RuntimeError(f"{label} regression failed; see {log_dir / (label + '.log')}")
            if process.poll() not in (None, 0):
                raise RuntimeError(f"{label} exited with {process.returncode}")
        time.sleep(0.2)
    for label, process in processes.items():
        code = process.returncode
        print(f"{label}: exit {code}")
        failed |= code != 0
    for handle in logs.values():
        handle.flush()
    for label in processes:
        text = (log_dir / f"{label}.log").read_text(encoding="utf-8")
        marker = f"GRINGE_HORSEMAN_NETWORK_{label.upper()} failures=0"
        failed |= marker not in text or any(error in text for error in ("SCRIPT ERROR:", "Parse Error:", "FAIL "))
        print(f"{label} log: {log_dir / (label + '.log')}")
        if marker not in text:
            print(text[-5000:])
except (RuntimeError, TimeoutError, subprocess.TimeoutExpired) as error:
    print(error, file=sys.stderr)
    failed = True
finally:
    for process in processes.values():
        if process.poll() is None:
            process.kill()
            process.wait()
    for handle in logs.values():
        handle.close()
sys.exit(1 if failed else 0)

