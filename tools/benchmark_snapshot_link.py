"""Replay a real world snapshot on loopback only, with 250 ms RTT / 512 kbps.

Run test_snapshot_stream.gd first to capture the fixture. No relay/service
requests, game audio, credentials, profiles, or user saves are involved.
"""
from __future__ import annotations
import asyncio
import json
import os
from pathlib import Path
import socket
import subprocess

ROOT = Path(__file__).resolve().parents[1]
ENGINE = Path(os.environ.get("GODOT_BIN",ROOT / "tools/Godot_v4.8-stable_win64_console.exe"))
OUTPUT = ROOT / "qa/network-performance"
RATE, LATENCY = 65536, .125


def free_port() -> int:
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


async def forward(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    # Pace serialization separately from propagation; otherwise each chunk
    # would incorrectly pay an extra RTT before the next could be read.
    queue: asyncio.Queue = asyncio.Queue(maxsize=512)

    async def read() -> None:
        end = 0.0
        try:
            while data := await reader.read(4096):
                end = max(end, asyncio.get_running_loop().time()) + len(data) / RATE
                await queue.put((end + LATENCY, data))
        finally:
            await queue.put((0, b""))

    task = asyncio.create_task(read())
    try:
        while True:
            delivery, data = await queue.get()
            if not data:
                return
            await asyncio.sleep(max(0, delivery - asyncio.get_running_loop().time()))
            writer.write(data)
            await writer.drain()
    finally:
        task.cancel()
        writer.close()


async def run(bounded: bool) -> dict:
    host_port, proxy_port = free_port(), free_port()
    mode = "bounded" if bounded else "baseline"
    tasks: set[asyncio.Task] = set()

    async def proxy(reader, writer):
        other_reader, other_writer = await asyncio.open_connection("127.0.0.1", host_port)
        pair = [asyncio.create_task(forward(reader, other_writer)),
                asyncio.create_task(forward(other_reader, writer))]
        tasks.update(pair)
        await asyncio.gather(*pair, return_exceptions=True)
        tasks.difference_update(pair)

    server = await asyncio.start_server(proxy, "127.0.0.1", proxy_port)
    base = [str(ENGINE), "--headless", "--path", str(ROOT), "--script",
            "res://tests/test_snapshot_link.gd", "--"] + (["--bounded"] if bounded else [])
    processes, files = [], []
    try:
        for role, port in [("host", host_port), ("guest", proxy_port)]:
            path = OUTPUT / f"link-{mode}-{role}.log"
            log = path.open("w", encoding="utf-8")
            files.append(log)
            process = await asyncio.create_subprocess_exec(
                *base, f"--port={port}", *(["--host"] if role == "host" else []),
                stdout=log, stderr=asyncio.subprocess.STDOUT,
                creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
            processes.append(process)
            if role == "host":
                for _ in range(100):
                    if "SNAPSHOT_LISTENING" in path.read_text(encoding="utf-8"):
                        break
                    if process.returncode is not None:
                        raise RuntimeError(path.read_text(encoding="utf-8"))
                    await asyncio.sleep(.1)
                else:
                    raise RuntimeError("Benchmark listener did not start")
        codes = await asyncio.wait_for(asyncio.gather(*(p.wait() for p in processes)), 55)
        if any(codes):
            raise RuntimeError(f"{mode} failed: {codes}; see {OUTPUT}")
        for role in ["host", "guest"]:
            text = (OUTPUT / f"link-{mode}-{role}.log").read_text(encoding="utf-8")
            if any(marker in text for marker in ["SCRIPT ERROR", "ERROR:", "FAIL "]):
                raise RuntimeError(text)
        return json.loads((OUTPUT / f"link-{mode}.json").read_text(encoding="utf-8"))
    finally:
        for process in processes:
            if process.returncode is None:
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
                else:
                    process.kill()
                await process.wait()
        server.close()
        await server.wait_closed()
        for task in tuple(tasks):
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
        for log in files:
            log.close()


async def main() -> None:
    before, after = await run(False), await run(True)
    assert after["action_delay_ms"] < before["action_delay_ms"] / 2
    assert after["p95_snapshot_ms"] < before["p95_snapshot_ms"] / 2
    print(json.dumps({"before": before, "after": after}, indent=2))


if __name__ == "__main__":
    asyncio.run(main())
