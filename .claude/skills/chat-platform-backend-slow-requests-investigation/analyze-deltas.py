#!/usr/bin/env python3
"""
Reads per-UUID JSON files produced by investigate-requests.sh and prints the
largest time gap per request, with the log messages immediately before and after it.

Usage:
    python3 analyze-deltas.py <output-dir>

Each <uuid>.json file in the directory must be an array:
    [ { "timestamp": "...", "message": "..." }, ... ]
"""
import json
import sys
from datetime import datetime
from pathlib import Path

if len(sys.argv) != 2:
    print(f"Usage: python3 {sys.argv[0]} <output-dir>", file=sys.stderr)
    sys.exit(1)

directory = Path(sys.argv[1])
if not directory.is_dir():
    print(f"ERROR: not a directory: {directory}", file=sys.stderr)
    sys.exit(1)

files = sorted(directory.glob("*.json"))
if not files:
    print(f"No .json files found in {directory}", file=sys.stderr)
    sys.exit(1)

for path in files:
    uuid = path.stem
    msgs = json.loads(path.read_text())

    if len(msgs) < 2:
        continue

    max_gap = 0.0
    max_before = max_after = ''
    for i in range(1, len(msgs)):
        t1 = datetime.fromisoformat(msgs[i - 1]['timestamp'].replace('Z', '+00:00'))
        t2 = datetime.fromisoformat(msgs[i]['timestamp'].replace('Z', '+00:00'))
        gap = (t2 - t1).total_seconds()
        if gap > max_gap:
            max_gap = gap
            max_before = msgs[i - 1]['message'][:120]
            max_after  = msgs[i]['message'][:120]

    print(f'UUID {uuid[:8]}...  max_gap={max_gap:.1f}s')
    print(f'  before: {max_before}')
    print(f'  after:  {max_after}')
    print()
