#!/usr/bin/env python3
"""
merge-reports.py

Merges multiple per-config report.json files produced by kibana-investigate
into a single report.json for use by classify-and-store.py.

Usage:
    python3 merge-reports.py <output_dir> [--date YYYY-MM-DD]

    <output_dir>  Directory containing per-config subdirs, each with a report.json.
                  The merged result is written to <output_dir>/report.json.
    --date        Date of the data being analysed (UTC). Stored as "data_date" in the
                  merged report so classify-and-store.py knows which date the errors
                  belong to. If omitted, inferred from the earliest "generated"
                  timestamp across input reports.

Example:
    python3 merge-reports.py /tmp/chat-errors-20260407-120000 --date 2026-04-07
"""

import argparse
import glob
import json
import os
import sys


def main():
    p = argparse.ArgumentParser(description="Merge per-config kibana-investigate reports")
    p.add_argument("output_dir", help="Directory containing per-config subdirs with report.json")
    p.add_argument("--date", default=None,
                   help="Date of the data (UTC, YYYY-MM-DD). If omitted, inferred from the "
                        "earliest 'generated' timestamp in the input reports.")
    args = p.parse_args()

    output_dir = args.output_dir
    pattern = f"{output_dir}/*/report.json"
    paths = sorted(glob.glob(pattern))

    if not paths:
        print(f"[ERROR] No report.json files found matching: {pattern}", file=sys.stderr)
        sys.exit(1)

    merged = {"summary": {"errors": []}, "environments": {}}
    seen = {}
    earliest_generated = None
    failed_envs = set()

    for path in paths:
        config_dir = os.path.dirname(path)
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
        # Track earliest generated timestamp to infer data date
        gen = r.get("generated", "")
        if gen and (earliest_generated is None or gen < earliest_generated):
            earliest_generated = gen
        # Collect environments that failed in this config run
        for status_file in glob.glob(f"{config_dir}/*.status"):
            with open(status_file) as sf:
                status = sf.read().strip()
            if status == "error":
                env_name = os.path.basename(status_file)[:-len(".status")]
                failed_envs.add(env_name)

    # Determine data_date: explicit --date > inferred from generated timestamps
    if args.date:
        merged["data_date"] = args.date
    elif earliest_generated:
        # "generated" is when the report was created (may be next day);
        # the data typically comes from the previous UTC day
        merged["data_date"] = earliest_generated[:10]
        print(f"[INFO] Inferred data_date={merged['data_date']} from earliest generated timestamp",
              file=sys.stderr)
    else:
        print("[WARN] No --date provided and no 'generated' field found in reports. "
              "classify-and-store.py will default to current UTC date.", file=sys.stderr)

    if failed_envs:
        merged["failed_environments"] = sorted(failed_envs)
        print(f"  Failed environments: {', '.join(sorted(failed_envs))}", file=sys.stderr)

    out_path = f"{output_dir}/report.json"
    with open(out_path, "w") as f:
        json.dump(merged, f, indent=2)

    date_info = f", data_date={merged.get('data_date', 'not set')}"
    print(f"Merged {len(paths)} report(s) → {len(merged['summary']['errors'])} errors{date_info} → {out_path}")


if __name__ == "__main__":
    main()
