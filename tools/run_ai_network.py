"""Run the AI flight/discovery regression through two real Godot ENet peers."""
from pathlib import Path

# Reuse the already-maintained cross-platform launcher and bounded shutdown logic.
runner = Path(__file__).with_name("run_seasonal_network.py").read_text(encoding="utf-8")
runner = runner.replace("tests/test_seasonal_network.gd", "tests/test_ai_network.gd")
runner = runner.replace("qa/seasonal-network", "qa/ai-network")
runner = runner.replace('"qa/seasonal-network"', '"qa/ai-network"')
runner = runner.replace("SEASONAL_NETWORK_", "AI_NETWORK_")
exec(compile(runner, str(Path(__file__)), "exec"))
