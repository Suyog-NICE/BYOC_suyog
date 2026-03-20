#!/usr/bin/env python3
"""
Generic log analysis tool for investigation results.
Reads per-correlation-value JSON files and produces structured analysis.

Supports multiple analysis modes:
  - time_gaps:  Find largest time gaps between consecutive log entries (default)
  - frequency:  Count most common message patterns
  - errors:     Extract and categorize error messages
  - summary:    Produce a high-level summary of all files

Usage:
    python3 analyze-results.py <output-dir> [--mode MODE] [--top N] [--timestamp-field FIELD]

Each JSON file in the directory must be an array:
    [ { "@timestamp": "...", "message": "...", ... }, ... ]
"""

import json
import re
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path


def parse_args():
    import argparse
    p = argparse.ArgumentParser(description="Analyze investigation results")
    p.add_argument("directory", help="Directory containing .json result files")
    p.add_argument("--mode", choices=["time_gaps", "frequency", "errors", "summary"],
                   default="time_gaps", help="Analysis mode (default: time_gaps)")
    p.add_argument("--top", type=int, default=20, help="Number of top results to show")
    p.add_argument("--timestamp-field", default="@timestamp",
                   help="Timestamp field name (default: @timestamp)")
    p.add_argument("--min-gap", type=float, default=0.0,
                   help="Minimum gap in seconds to report (time_gaps mode)")
    return p.parse_args()


def load_files(directory: Path):
    """Load all JSON files from the directory."""
    files = sorted(f for f in directory.glob("*.json") if f.name != "attributes.json")
    if not files:
        print(f"No .json files found in {directory}", file=sys.stderr)
        sys.exit(1)

    results = {}
    for path in files:
        name = path.stem
        try:
            data = json.loads(path.read_text())
            if isinstance(data, list) and len(data) > 0:
                results[name] = data
        except (json.JSONDecodeError, Exception) as e:
            print(f"WARN: Skipping {path.name}: {e}", file=sys.stderr)
    return results


def parse_timestamp(ts_str):
    """Parse ISO8601 timestamp string."""
    ts_str = ts_str.replace("Z", "+00:00")
    return datetime.fromisoformat(ts_str)


def analyze_time_gaps(results, ts_field, min_gap):
    """Find the largest time gap in each file's log entries."""
    print(f"{'='*70}")
    print(f" Time Gap Analysis — {len(results)} file(s)")
    print(f"{'='*70}")
    print()

    gap_summary = []

    for name, msgs in results.items():
        if len(msgs) < 2:
            continue

        max_gap = 0.0
        max_before = max_after = ""
        total_duration = 0.0

        try:
            first_ts = parse_timestamp(msgs[0].get(ts_field, ""))
            last_ts = parse_timestamp(msgs[-1].get(ts_field, ""))
            total_duration = (last_ts - first_ts).total_seconds()
        except (ValueError, KeyError):
            pass

        gaps = []
        for i in range(1, len(msgs)):
            try:
                t1 = parse_timestamp(msgs[i - 1].get(ts_field, ""))
                t2 = parse_timestamp(msgs[i].get(ts_field, ""))
                gap = (t2 - t1).total_seconds()
                if gap >= min_gap:
                    gaps.append({
                        "gap": gap,
                        "before": (msgs[i - 1].get("message", "") or "")[:150],
                        "after": (msgs[i].get("message", "") or "")[:150],
                    })
                if gap > max_gap:
                    max_gap = gap
                    max_before = (msgs[i - 1].get("message", "") or "")[:150]
                    max_after = (msgs[i].get("message", "") or "")[:150]
            except (ValueError, KeyError):
                continue

        short_name = name[:12] + "..." if len(name) > 15 else name
        print(f"--- {name} ---")
        print(f"  entries={len(msgs)}  total_duration={total_duration:.1f}s  max_gap={max_gap:.1f}s")
        if max_gap > 0:
            print(f"  before: {max_before}")
            print(f"  after:  {max_after}")

            # Show top 3 gaps if there are multiple significant ones
            significant_gaps = sorted(gaps, key=lambda g: g["gap"], reverse=True)[:3]
            if len(significant_gaps) > 1:
                print(f"  top gaps:")
                for g in significant_gaps:
                    print(f"    {g['gap']:.1f}s: {g['before'][:80]} -> {g['after'][:80]}")
        print()

        gap_summary.append({
            "name": name,
            "max_gap": max_gap,
            "total_duration": total_duration,
            "entries": len(msgs),
            "before": max_before,
            "after": max_after,
        })

    # Overall summary
    if gap_summary:
        print(f"{'='*70}")
        print(f" Gap Pattern Summary")
        print(f"{'='*70}")

        # Group by "before" message pattern (first 60 chars)
        pattern_groups = Counter()
        for g in gap_summary:
            pattern = g["before"][:60] if g["before"] else "(empty)"
            pattern_groups[pattern] += 1

        print(f"\nMost common gap patterns (message before the gap):")
        for pattern, count in pattern_groups.most_common(10):
            pct = count / len(gap_summary) * 100
            print(f"  [{count}/{len(gap_summary)} = {pct:.0f}%] {pattern}")

        avg_gap = sum(g["max_gap"] for g in gap_summary) / len(gap_summary)
        max_of_max = max(g["max_gap"] for g in gap_summary)
        print(f"\n  Average max gap: {avg_gap:.1f}s")
        print(f"  Largest gap:     {max_of_max:.1f}s")
    print()


def analyze_frequency(results, top_n):
    """Count most common message patterns across all files."""
    print(f"{'='*70}")
    print(f" Message Frequency Analysis — {len(results)} file(s)")
    print(f"{'='*70}")
    print()

    all_messages = Counter()
    normalized_messages = Counter()

    for name, msgs in results.items():
        for msg in msgs:
            raw = msg.get("message", "") or ""
            all_messages[raw[:200]] += 1
            # Normalize: remove UUIDs, numbers, timestamps for pattern matching
            normalized = re.sub(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '<UUID>', raw)
            normalized = re.sub(r'\b\d+\b', '<N>', normalized)
            normalized = re.sub(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[.\d]*Z?', '<TS>', normalized)
            normalized_messages[normalized[:200]] += 1

    print(f"Top {top_n} normalized message patterns:")
    print("-" * 70)
    for pattern, count in normalized_messages.most_common(top_n):
        print(f"  [{count:>5}x] {pattern}")
    print()


def analyze_errors(results, top_n):
    """Extract and categorize error-related messages."""
    print(f"{'='*70}")
    print(f" Error Analysis — {len(results)} file(s)")
    print(f"{'='*70}")
    print()

    error_patterns = Counter()
    error_examples = {}  # pattern -> first example

    error_keywords = re.compile(
        r'(?i)(error|exception|fail|fatal|critical|timeout|refused|rejected|denied|crash|panic|broken)',
    )

    for name, msgs in results.items():
        for msg in msgs:
            raw = msg.get("message", "") or ""
            if error_keywords.search(raw):
                # Normalize for grouping
                normalized = re.sub(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '<UUID>', raw)
                normalized = re.sub(r'\b\d+\b', '<N>', normalized)[:200]
                error_patterns[normalized] += 1
                if normalized not in error_examples:
                    error_examples[normalized] = {"file": name, "raw": raw[:300]}

    if not error_patterns:
        print("No error-related messages found.")
        print()
        return

    print(f"Found {sum(error_patterns.values())} error messages in {len(error_patterns)} patterns:")
    print("-" * 70)
    for pattern, count in error_patterns.most_common(top_n):
        example = error_examples.get(pattern, {})
        print(f"\n  [{count:>5}x] {pattern}")
        if example:
            print(f"          file: {example['file']}")
    print()


def analyze_summary(results, ts_field):
    """High-level summary of all result files."""
    print(f"{'='*70}")
    print(f" Investigation Summary — {len(results)} file(s)")
    print(f"{'='*70}")
    print()

    total_entries = 0
    total_errors = 0
    durations = []
    error_keywords = re.compile(r'(?i)(error|exception|fail|fatal|timeout)')

    for name, msgs in results.items():
        total_entries += len(msgs)
        file_errors = sum(1 for m in msgs if error_keywords.search(m.get("message", "") or ""))
        total_errors += file_errors

        if len(msgs) >= 2:
            try:
                first = parse_timestamp(msgs[0].get(ts_field, ""))
                last = parse_timestamp(msgs[-1].get(ts_field, ""))
                dur = (last - first).total_seconds()
                durations.append(dur)
                status = "OK" if file_errors == 0 else f"ERRORS({file_errors})"
                print(f"  {name[:40]:<42} entries={len(msgs):<5} duration={dur:.1f}s  {status}")
            except (ValueError, KeyError):
                print(f"  {name[:40]:<42} entries={len(msgs):<5} duration=?  errors={file_errors}")

    print()
    print(f"  Total files:   {len(results)}")
    print(f"  Total entries: {total_entries}")
    print(f"  Total errors:  {total_errors}")
    if durations:
        print(f"  Avg duration:  {sum(durations)/len(durations):.1f}s")
        print(f"  Max duration:  {max(durations):.1f}s")
    print()


def main():
    args = parse_args()
    directory = Path(args.directory)

    if not directory.is_dir():
        print(f"ERROR: not a directory: {directory}", file=sys.stderr)
        sys.exit(1)

    results = load_files(directory)
    if not results:
        print("No valid result files to analyze.", file=sys.stderr)
        sys.exit(1)

    if args.mode == "time_gaps":
        analyze_time_gaps(results, args.timestamp_field, args.min_gap)
    elif args.mode == "frequency":
        analyze_frequency(results, args.top)
    elif args.mode == "errors":
        analyze_errors(results, args.top)
    elif args.mode == "summary":
        analyze_summary(results, args.timestamp_field)


if __name__ == "__main__":
    main()
