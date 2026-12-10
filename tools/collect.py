#!/usr/bin/env python3
"""Run every day benchmark (Zig + Rust) and collect the machine-readable lines
both harnesses print on stdout into bench.jsonl.

The human prose line stays on stderr, so stdout only carries JSON objects (plus,
for the Rust binaries, the answer lines). This script filters those out.

Usage: python3 tools/collect.py [--skip-build]
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "bench.jsonl"


def run(cmd, cwd=ROOT):
    print(f"$ {' '.join(str(c) for c in cmd)}", file=sys.stderr)
    subprocess.run(cmd, cwd=cwd, check=True)


def collect(exe):
    """Run one day binary, return the JSON objects found on its stdout."""
    proc = subprocess.run([str(exe)], capture_output=True, text=True)
    rows = []
    for line in proc.stdout.splitlines():
        line = line.strip()
        if line.startswith("{"):
            rows.append(json.loads(line))
    if proc.returncode != 0:
        print(f"  ! {exe} exited {proc.returncode}", file=sys.stderr)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-build", action="store_true", help="reuse existing binaries")
    args = ap.parse_args()

    if not args.skip_build:
        run(["zig", "build", "bench_all"])
        run(["cargo", "build", "--release"], cwd=ROOT / "rust")

    rows = []
    # One bench_all binary per language runs all 20 benchmarks in one place.
    for lang, exe in (
        ("zig", ROOT / "zig-out" / "bin" / "bench_all"),
        ("rust", ROOT / "rust" / "target" / "release" / "bench_all"),
    ):
        found = collect(exe)
        print(f"  {lang}: {len(found)} benchmarks", file=sys.stderr)
        rows.extend(found)

    OUT.write_text("".join(json.dumps(r, separators=(",", ":")) + "\n" for r in rows))
    print(f"wrote {len(rows)} rows to {OUT.relative_to(ROOT)}", file=sys.stderr)


if __name__ == "__main__":
    main()