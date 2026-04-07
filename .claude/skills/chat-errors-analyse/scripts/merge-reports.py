#!/usr/bin/env python3
"""
merge-reports.py

Merges multiple per-config report.json files produced by kibana-investigate
into a single report.json for use by classify-and-store.py.

Usage:
    python3 merge-reports.py <output_dir>

    <output_dir>  Directory containing per-config subdirs, each with a report.json.
                  The merged result is written to <output_dir>/report.json.

Example:
    python3 merge-reports.py /tmp/chat-errors-20260407-120000
"""

import glob
import json
import sys


def main():
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <output_dir>", file=sys.stderr)
        sys.exit(1)

    output_dir = sys.argv[1]
    pattern = f"{output_dir}/*/report.json"
    paths = sorted(glob.glob(pattern))

    if not paths:
        print(f"[ERROR] No report.json files found matching: {pattern}", file=sys.stderr)
        sys.exit(1)

    merged = {"summary": {"errors": []}, "environments": {}}
    seen = {}

    for path in paths:
        with open(path) as f:
            r = json.load(f)
        merged["environments"].update(r.get("environments", {}))
        for e in r.get("summary", {}).get("errors", []):
            lbl = e["label"]
            if lbl not in seen:
                seen[lbl] = e
                merged["summary"]["errors"].append(e)
            else:
                seen[lbl]["total_count"] += e.get("total_count", 0)

    out_path = f"{output_dir}/report.json"
    with open(out_path, "w") as f:
        json.dump(merged, f, indent=2)

    print(f"Merged {len(paths)} report(s) → {len(merged['summary']['errors'])} errors → {out_path}")


if __name__ == "__main__":
    main()
