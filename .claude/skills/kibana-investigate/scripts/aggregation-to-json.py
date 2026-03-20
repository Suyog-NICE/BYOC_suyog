#!/usr/bin/env python3
"""Merge per-env aggregations.json files into one consolidated aggregation-report.json.

Scans <input-dir>/<env>/aggregations.json for all subdirectories, merges attribute
values across environments, and computes global totals and per-env percentages.

Usage:
    python3 aggregation-to-json.py --input-dir /tmp/investigation-chat-usage-... --output /tmp/.../aggregation-report.json
    python3 aggregation-to-json.py --input-dir /tmp/... --title "Chat Usage" --output report.json
"""

import argparse
import json
import os
import sys
from datetime import datetime, timezone


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _load_env_aggregations(input_dir: str) -> list:
    """Scan subdirectories for aggregations.json files and return list of dicts."""
    entries = []
    try:
        subdirs = sorted(os.listdir(input_dir))
    except OSError as exc:
        print(f'Error reading input directory: {exc}', file=sys.stderr)
        sys.exit(1)

    for name in subdirs:
        path = os.path.join(input_dir, name, 'aggregations.json')
        if not os.path.isfile(path):
            continue
        try:
            with open(path, encoding='utf-8') as f:
                data = json.load(f)
            entries.append((name, data))
        except (json.JSONDecodeError, OSError) as exc:
            print(f'Warning: could not read {path}: {exc}', file=sys.stderr)

    return entries


def _compute_env_total(attributes: dict) -> int:
    """Total events for an env = sum of values in sdk_platform if present, else first attribute."""
    if not attributes:
        return 0
    attr = attributes.get('sdk_platform') or next(iter(attributes.values()), [])
    return sum(entry.get('current', 0) for entry in attr)


def _merge_global_attributes(env_entries: list) -> dict:
    """Sum attribute values across all environments."""
    global_attrs: dict = {}
    for _env_name, data in env_entries:
        for attr_name, values in data.get('attributes', {}).items():
            if attr_name not in global_attrs:
                global_attrs[attr_name] = {}
            for entry in values:
                val = entry.get('value', '')
                current = entry.get('current', 0)
                global_attrs[attr_name][val] = global_attrs[attr_name].get(val, 0) + current
    return global_attrs


def _merge_global_previous(env_entries: list) -> dict:
    """Sum previous-period attribute values across all environments."""
    global_prev: dict = {}
    for _env_name, data in env_entries:
        for attr_name, values in data.get('attributes', {}).items():
            if attr_name not in global_prev:
                global_prev[attr_name] = {}
            for entry in values:
                if 'previous' not in entry:
                    continue
                val = entry.get('value', '')
                prev = entry.get('previous', 0)
                global_prev[attr_name][val] = global_prev[attr_name].get(val, 0) + prev
    return global_prev


def _format_global_attributes(global_attrs: dict, global_prev: dict, with_comparison: bool) -> dict:
    """Convert merged dicts into sorted lists with percentages."""
    result = {}
    for attr_name, value_counts in global_attrs.items():
        total = sum(value_counts.values())
        prev_map = global_prev.get(attr_name, {}) if with_comparison else {}
        rows = []
        for val, current in sorted(value_counts.items(), key=lambda x: -x[1]):
            pct = round(current / total * 100, 1) if total else 0.0
            row: dict = {'value': val, 'current': current, 'pct': pct}
            if with_comparison and val in prev_map:
                prev = prev_map[val]
                row['previous'] = prev
                if prev:
                    row['change_pct'] = round((current - prev) / prev * 100, 1)
                else:
                    row['change_pct'] = None
            rows.append(row)
        result[attr_name] = rows
    return result


# ---------------------------------------------------------------------------
# Main assembly
# ---------------------------------------------------------------------------

def build_report(input_dir: str, title: str) -> dict:
    env_entries = _load_env_aggregations(input_dir)
    if not env_entries:
        print('Warning: no aggregations.json files found', file=sys.stderr)

    # Detect whether comparison mode is active (any env has a previous value)
    with_comparison = any(
        any('previous' in entry for values in data.get('attributes', {}).values() for entry in values)
        for _name, data in env_entries
    )

    # Detect time_range_hours from first entry that has it
    time_range_hours = 72
    for _name, data in env_entries:
        if 'time_range_hours' in data:
            time_range_hours = data['time_range_hours']
            break

    # Global attribute merge
    global_attrs_raw = _merge_global_attributes(env_entries)
    global_prev_raw = _merge_global_previous(env_entries) if with_comparison else {}
    global_attributes = _format_global_attributes(global_attrs_raw, global_prev_raw, with_comparison)

    # Global total = sum first attribute values globally
    if global_attrs_raw:
        first_attr = global_attrs_raw.get('sdk_platform') or global_attrs_raw[next(iter(global_attrs_raw))]
        global_total = sum(first_attr.values())
    else:
        global_total = 0

    unique_values_count = sum(len(vals) for vals in global_attrs_raw.values())

    # Per-environment section
    environments: dict = {}
    for env_name, data in env_entries:
        env_total = _compute_env_total(data.get('attributes', {}))
        pct_of_global = round(env_total / global_total * 100, 1) if global_total else 0.0
        environments[env_name] = {
            'total_events': env_total,
            'pct_of_global': pct_of_global,
            'attributes': data.get('attributes', {}),
        }

    return {
        'generated': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
        'title': title,
        'time_range_hours': time_range_hours,
        'compared_with_7d_prior': with_comparison,
        'global_totals': {
            'total_events': global_total,
            'env_count': len(env_entries),
            'attribute_count': len(global_attrs_raw),
            'unique_values_count': unique_values_count,
        },
        'global_attributes': global_attributes,
        'environments': environments,
    }


def main():
    parser = argparse.ArgumentParser(
        description='Merge per-env aggregations.json files into a consolidated aggregation-report.json'
    )
    parser.add_argument('--input-dir', required=True,
                        help='Directory containing per-env subdirectories with aggregations.json')
    parser.add_argument('--output', required=True, help='Output JSON file path')
    parser.add_argument('--title', default='Attribute Aggregation Report',
                        help='Report title (default: "Attribute Aggregation Report")')
    args = parser.parse_args()

    report = build_report(args.input_dir, args.title)

    with open(args.output, 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=2, ensure_ascii=False)

    env_count = report['global_totals']['env_count']
    attr_count = report['global_totals']['attribute_count']
    print(f'Aggregation report written to: {args.output}')
    print(f'  Environments: {env_count}  |  Attributes: {attr_count}  |  '
          f'Total events: {report["global_totals"]["total_events"]:,}')


if __name__ == '__main__':
    main()
