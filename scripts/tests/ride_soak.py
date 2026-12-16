#!/usr/bin/env python3
"""Record Linux process RSS and generate a standalone SVG chart."""
import argparse
import csv
import os
from pathlib import Path
import subprocess
import tempfile
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new directory for measurements")
    parser.add_argument("--seconds", type=int, default=7200)
    parser.add_argument("--interval", type=float, default=10)
    args = parser.parse_args()
    if args.seconds < 12 or not (0 < args.interval < args.seconds):
        parser.error("duration must be at least 12s, with an interval shorter than it")
    if not Path("/proc/self/status").exists():
        parser.error("Linux /proc is required")
    args.output.mkdir()
    root = Path(__file__).resolve().parents[2]
    samples = []
    with tempfile.TemporaryDirectory(prefix="postmark-soak-") as isolated:
        env = dict(os.environ)
        for name in ("DATA", "CONFIG", "CACHE"):
            env[f"XDG_{name}_HOME"] = str(Path(isolated) / name.lower())
        command = [env.get("GODOT", "godot"), "--headless", "--path", str(root)]
        with (args.output / "godot.log").open("w") as log:
            subprocess.run(command + ["--import"], env=env, stdout=log,
                           stderr=subprocess.STDOUT, check=True, timeout=180)
            with subprocess.Popen(
                command + ["--script", "res://scripts/tests/ride_soak.gd",
                           "--", str(args.seconds)],
                env=env, stdout=log, stderr=subprocess.STDOUT,
            ) as game, (args.output / "memory.csv").open("w", newline="") as output:
                writer = csv.writer(output)
                writer.writerow(["elapsed_seconds", "rss_kib"])
                start = time.monotonic()
                try:
                    while game.poll() is None:
                        elapsed = time.monotonic() - start
                        if elapsed > args.seconds + 120:
                            raise RuntimeError("Godot exceeded the two-minute grace period")
                        try:
                            status = Path(f"/proc/{game.pid}/status").read_text()
                        except (ProcessLookupError, FileNotFoundError):
                            break
                        rss = next((int(row.split()[1]) for row in status.splitlines()
                                    if row.startswith("VmRSS:")), None)
                        if rss is not None and rss > 0:
                            samples.append((elapsed, rss))
                            writer.writerow([f"{elapsed:.3f}", rss])
                            output.flush()
                        time.sleep(min(args.interval, max(0.1, args.seconds + 120 - elapsed)))
                finally:
                    if game.poll() is None:
                        game.terminate()
                        try:
                            game.wait(timeout=10)
                        except subprocess.TimeoutExpired:
                            game.kill()
                    game.wait()
                elapsed = time.monotonic() - start
                if samples:
                    graph(samples, args.output / "memory.svg")
                if game.returncode != 0 or elapsed < args.seconds or len(samples) < 2:
                    raise SystemExit("Incomplete soak; inspect godot.log and memory.csv")
    print(f"Sampled {len(samples)} times over {elapsed:.1f}s")


def graph(samples, path):
    peak = max(rss for _, rss in samples) / 1024
    final = samples[-1][0]
    points = " ".join(f"{80 + 600*t/max(1, final):.1f},{255 - 210*r/(peak*1024):.1f}"
                      for t, r in samples)
    path.write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" width="720" height="310" role="img">
<title>Postmark Valley soak: process resident memory over time</title>
<rect width="720" height="310" fill="#fff"/>
<g fill="#17263a" font-family="sans-serif" font-size="14">
<text x="80" y="24">Process resident memory (MiB)</text>
<text x="18" y="50">{peak:.1f}</text><text x="60" y="260">0</text>
<text x="80" y="285">0 minutes</text><text x="592" y="285">{final/60:.1f} minutes</text>
</g>
<path d="M80 45 V255 H680" stroke="#17263a" fill="none"/>
<polyline points="{points}" fill="none" stroke="#1264a3" stroke-width="2"/>
</svg>
""", encoding="utf8")


if __name__ == "__main__":
    main()
