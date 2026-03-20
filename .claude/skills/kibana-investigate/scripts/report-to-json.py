#!/usr/bin/env python3
"""Parse an AI-generated markdown investigation report → structured JSON.

Primary mode: extracts ```json blocks that the analysis agent embeds per environment.
Fallback mode: parses the markdown tables directly (for older reports without JSON blocks).
After collecting all per-environment entries, computes a cross-environment summary.

Usage:
    python3 report-to-json.py --input report.md --output report.json
    python3 report-to-json.py --input report.md          # JSON to stdout
    cat report.md | python3 report-to-json.py            # stdin → stdout
"""

import argparse
import json
import re
import sys
from datetime import datetime, timezone

PRIORITY_ORDER = {"high": 0, "medium": 1, "low": 2}


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def highest_priority(p1: str, p2: str) -> str:
    """Return whichever of p1/p2 is most severe."""
    if PRIORITY_ORDER.get(p1.lower(), 99) <= PRIORITY_ORDER.get(p2.lower(), 99):
        return p1
    return p2


def strip_backticks(s: str) -> str:
    return re.sub(r'^`+|`+$', '', s.strip()).strip()


def parse_example_traces(s: str) -> list:
    """'`abc-123`, `def-456`' → ['abc-123', 'def-456']"""
    return [strip_backticks(t) for t in re.split(r',\s*', s) if t.strip() and t.strip() != '—']


def parse_attributes_cell(s: str) -> dict:
    """'12345 (40), 67890 (15), (none) (5)' → {'12345': 40, '67890': 15, '(none)': 5}"""
    result = {}
    # Match: <value> (<count>)  where value may include spaces but not parens
    for m in re.finditer(r'(\([^)]+\)|[^,(]+?)\s+\((\d+)\)', s):
        key = strip_backticks(m.group(1).strip())
        if key:
            result[key] = int(m.group(2))
    return result


# ---------------------------------------------------------------------------
# JSON-block extraction (primary mode)
# ---------------------------------------------------------------------------

def extract_json_blocks(content: str) -> list:
    """Extract all ```json blocks from markdown that contain an 'env' key."""
    blocks = re.findall(r'```json\s*(.*?)\s*```', content, re.DOTALL)
    results = []
    for block in blocks:
        try:
            data = json.loads(block)
            if isinstance(data, dict) and 'env' in data:
                results.append(data)
        except json.JSONDecodeError:
            pass
    return results


# ---------------------------------------------------------------------------
# Markdown table parsing (fallback mode)
# ---------------------------------------------------------------------------

def _parse_errors_table(lines: list, start: int) -> tuple:
    """Parse the errors markdown table starting at line index start.
    Returns (list_of_error_dicts, next_line_index)."""
    errors = []
    i = start
    header_seen = False
    while i < len(lines):
        stripped = lines[i].strip()
        if not stripped.startswith('|'):
            break
        cells = [c.strip() for c in stripped.strip('|').split('|')]
        # Separator row
        if all(re.match(r'^:?-+:?$', c) for c in cells if c):
            i += 1
            continue
        # Header row
        if not header_seen:
            header_seen = True
            i += 1
            continue
        # Data row — expect: label | priority | count | description | recommendation | traces
        if len(cells) >= 3:
            errors.append({
                'label': strip_backticks(cells[0]),
                'priority': strip_backticks(cells[1]),
                'count': int(cells[2]) if re.match(r'^\d+$', cells[2]) else 0,
                'description': cells[3].strip() if len(cells) > 3 else '',
                'recommendation': cells[4].strip() if len(cells) > 4 else '',
                'example_traces': parse_example_traces(cells[5]) if len(cells) > 5 else [],
            })
        i += 1
    return errors, i


def _parse_attributes_table(lines: list, start: int) -> tuple:
    """Parse the attributes markdown table. Returns (dict, next_line_index)."""
    attrs = {}
    i = start
    header_seen = False
    while i < len(lines):
        stripped = lines[i].strip()
        if not stripped.startswith('|'):
            break
        cells = [c.strip() for c in stripped.strip('|').split('|')]
        if all(re.match(r'^:?-+:?$', c) for c in cells if c):
            i += 1
            continue
        if not header_seen:
            header_seen = True
            i += 1
            continue
        if len(cells) >= 2:
            attr_name = strip_backticks(cells[0])
            attr_values = parse_attributes_cell(cells[1])
            if attr_name and attr_values:
                attrs[attr_name] = attr_values
        i += 1
    return attrs, i


def parse_markdown_env(section_lines: list) -> dict | None:
    """Parse a '### ENV ...' section into a per-env dict."""
    if not section_lines:
        return None
    header = re.sub(r'^#+\s*', '', section_lines[0]).strip()

    # Split on em-dash (—), en-dash (–), or double-hyphen (--)
    parts = re.split(r'\s*(?:—|–|--)\s*', header, maxsplit=1)
    if len(parts) < 2:
        return None

    env = parts[0].strip()
    rest = parts[1].strip()

    entry: dict = {'env': env}

    if re.search(r'no spikes', rest, re.IGNORECASE):
        entry['status'] = 'no_spikes'
        return entry

    if re.search(r'error', rest, re.IGNORECASE) and not re.search(r'\d+\s+error', rest):
        entry['status'] = 'error'
        entry['error'] = rest
        return entry

    entry['status'] = 'spikes'

    # "3 spike(s) · 45 errors · 1h 30m"
    m = re.search(r'(\d+)\s+spike', rest)
    if m:
        entry['spike_count'] = int(m.group(1))
    m = re.search(r'(\d+)\s+error', rest)
    if m:
        entry['total_errors'] = int(m.group(1))
    segs = [s.strip() for s in re.split(r'[·•]', rest)]
    if len(segs) >= 3:
        entry['duration'] = segs[-1]

    # Walk body lines
    i = 1
    current_section = None
    errors: list = []
    attributes: dict = {}
    evidence: list = []

    while i < len(section_lines):
        line = section_lines[i]
        stripped = line.strip()

        # Component / Confidence
        m = re.search(r'\*\*Component:\*\*\s*`?([^`|<\n]+)`?', stripped)
        if m:
            entry['component'] = m.group(1).strip().rstrip('`')
        m = re.search(r'\*\*Investigated events:\*\*\s*(\d+)', stripped)
        if m:
            entry['total_errors'] = int(m.group(1))
        m = re.search(r'\*\*Confidence:\*\*\s*(\w+)', stripped)
        if m:
            entry['confidence'] = m.group(1).strip()

        # Root cause (single line)
        m = re.match(r'\*\*Root cause:\*\*\s*(.*)', stripped)
        if m:
            entry['root_cause'] = m.group(1).strip()
            current_section = None
            i += 1
            continue

        # Section markers
        if re.search(r'\*\*Errors:\*\*', stripped):
            current_section = 'errors'
            i += 1
            errors, i = _parse_errors_table(section_lines, i)
            continue
        elif re.search(r'\*\*Attributes:\*\*', stripped):
            current_section = 'attributes'
            i += 1
            attributes, i = _parse_attributes_table(section_lines, i)
            continue
        elif re.search(r'\*\*Evidence:\*\*', stripped):
            current_section = 'evidence'
        elif current_section == 'evidence':
            m = re.match(r'[-*]\s+(.*)', stripped)
            if m:
                evidence.append(m.group(1).strip())

        i += 1

    if errors:
        entry['errors'] = errors
    if attributes:
        entry['attributes'] = attributes
    if evidence:
        entry['evidence'] = evidence

    return entry


def parse_markdown_fallback(content: str) -> list:
    """Split markdown into ### sections and parse each."""
    results = []
    # Split keeping the delimiter
    sections = re.split(r'(?=\n###\s)', '\n' + content)
    for section in sections:
        lines = section.strip().split('\n')
        if lines and re.match(r'^###\s', lines[0]):
            entry = parse_markdown_env(lines)
            if entry and 'env' in entry:
                results.append(entry)
    return results


# ---------------------------------------------------------------------------
# Summary computation
# ---------------------------------------------------------------------------

def _base_env(composite_key: str) -> str:
    """Extract the base environment name from a composite 'env / component' key."""
    return composite_key.split(' / ')[0].strip()


def compute_summary(envs: dict) -> dict:
    # Count unique base environments (not composite env/component keys)
    spiking_envs = set()
    clean_envs = set()
    error_envs = set()
    components_with_spikes = 0
    for key, e in envs.items():
        base = _base_env(key)
        if e.get('status') == 'spikes':
            spiking_envs.add(base)
            components_with_spikes += 1
        elif e.get('status') == 'no_spikes':
            clean_envs.add(base)
        elif e.get('status') == 'error':
            error_envs.add(base)
    envs_with_spikes = len(spiking_envs)
    envs_clean = len(clean_envs)
    envs_error = len(error_envs)

    label_data: dict = {}
    for env_name, env in envs.items():
        if env.get('status') != 'spikes':
            continue
        for err in env.get('errors', []):
            label = err.get('label', '')
            if not label:
                continue
            if label not in label_data:
                label_data[label] = {
                    'label': label,
                    'priority': err.get('priority', 'Low'),
                    'total_count': 0,
                    'env_count': 0,
                    'envs': [],
                }
            label_data[label]['total_count'] += err.get('count', 0)
            label_data[label]['env_count'] += 1
            label_data[label]['envs'].append(env_name)
            label_data[label]['priority'] = highest_priority(
                label_data[label]['priority'], err.get('priority', 'Low')
            )

    errors = sorted(
        label_data.values(),
        key=lambda x: (-x['env_count'], -x['total_count'])
    )

    return {
        'envs_with_spikes': envs_with_spikes,
        'components_with_spikes': components_with_spikes,
        'envs_clean': envs_clean,
        'envs_error': envs_error,
        'errors': errors,
    }


# ---------------------------------------------------------------------------
# Metadata extraction
# ---------------------------------------------------------------------------

def extract_metadata(content: str) -> tuple:
    title = 'Kibana Investigation'
    time_range = {}

    for line in content.split('\n'):
        stripped = line.strip()
        m = re.match(r'^#\s+(.+)', stripped)
        if m:
            title = m.group(1).strip()
            break

    m = re.search(
        r'(\d{4}-\d{2}-\d{2}T[\d:]+)\s*(?:→|->|to)\s*(\d{4}-\d{2}-\d{2}T[\d:]+)',
        content
    )
    if m:
        time_range = {'from': m.group(1), 'to': m.group(2)}

    return title, time_range


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def parse_report(content: str) -> dict:
    # Primary: extract embedded JSON blocks
    env_entries = extract_json_blocks(content)
    source = 'json-blocks'

    if not env_entries:
        # Fallback: parse markdown tables
        env_entries = parse_markdown_fallback(content)
        source = 'markdown-parse'

    if not env_entries:
        print('Warning: no environment entries found in report', file=sys.stderr)

    title, time_range = extract_metadata(content)

    envs = {}
    for entry in env_entries:
        env_name = entry.get('env')
        if env_name:
            component = entry.get('component', '')
            key = f'{env_name} / {component}' if component else env_name
            # Deduplicate: if key already exists, append a suffix
            if key in envs:
                i = 2
                while f'{key} ({i})' in envs:
                    i += 1
                key = f'{key} ({i})'
            entry_copy = {k: v for k, v in entry.items() if k != 'env'}
            envs[key] = entry_copy

    summary = compute_summary(envs)

    result: dict = {
        'generated': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
        'title': title,
        '_source': source,
    }
    if time_range:
        result['time_range'] = time_range
    result['summary'] = summary
    result['environments'] = envs

    return result


def main():
    parser = argparse.ArgumentParser(description='Parse markdown investigation report to JSON')
    parser.add_argument('--input', help='Input markdown file (default: stdin)')
    parser.add_argument('--output', help='Output JSON file (default: stdout)')
    args = parser.parse_args()

    if args.input:
        with open(args.input, encoding='utf-8') as f:
            content = f.read()
    else:
        content = sys.stdin.read()

    result = parse_report(content)
    output = json.dumps(result, indent=2, ensure_ascii=False)

    if args.output:
        with open(args.output, 'w', encoding='utf-8') as f:
            f.write(output)
        print(f'JSON report written to: {args.output}', file=sys.stderr)
    else:
        print(output)


if __name__ == '__main__':
    main()
