#!/usr/bin/env python3
"""Render a structured investigation JSON report (from report-to-json.py) to HTML.

Dashboard-style report with collapsible sections, sortable tables, and
per-environment cards.  All major blocks are wrapped in <details> so the
report stays navigable even with many environments and error types.

Uses the shared CSS/template from _report_template.py.

Usage:
    python3 json-to-html.py --input report.json --output report.html
    python3 json-to-html.py --input report.json --title "My Report" --output report.html
"""

import argparse
import html
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _report_template import _CSS, _HTML_TEMPLATE  # noqa: E402

PRIORITY_ORDER = {"high": 0, "medium": 1, "low": 2}

# ---------------------------------------------------------------------------
# Extra CSS for dashboard sections (same pattern as aggregation-to-html.py)
# ---------------------------------------------------------------------------

_EXTRA_CSS = """\
  /* ---- Dashboard sections ---- */
  details.section-card {
    border: 1px solid var(--border);
    border-radius: 8px;
    margin: 1rem 0;
  }
  details.section-card > summary {
    background: var(--card-bg);
    padding: 0.75rem 1rem;
    cursor: pointer;
    user-select: none;
    font-weight: 600;
    font-size: 1.1rem;
    list-style: none;
    display: flex;
    align-items: center;
    gap: 0.5rem;
    border-radius: 8px;
    color: var(--accent);
  }
  details.section-card[open] > summary {
    border-radius: 8px 8px 0 0;
    border-bottom: 1px solid var(--border);
  }
  details.section-card > summary::-webkit-details-marker { display: none; }
  details.section-card > summary::marker { display: none; }
  details.section-card > summary::before {
    content: "▶"; display: inline-block; font-size: 0.6em;
    color: var(--accent); transition: transform 0.15s ease; flex-shrink: 0;
  }
  details.section-card[open] > summary::before { transform: rotate(90deg); }
  .section-content { padding: 0.75rem 1rem 1rem; }

  /* ---- Summary chips ---- */
  .chip { display: inline-block; padding: 0.1em 0.5em; border-radius: 4px;
          font-size: 0.75em; font-weight: 400; margin-left: 0.5rem;
          background: var(--code-bg); color: var(--muted); }
  .chip-high { background: var(--red-bg); color: var(--red-fg); }
  .chip-warn { background: var(--yellow-bg); color: var(--yellow-fg); }
  .chip-ok   { background: var(--green-bg); color: var(--green-fg); }

  /* ---- Show more / less ---- */
  .show-toggle { display: inline-block; margin: 0.5rem 0; padding: 0.3rem 0.8rem;
                 font-size: 0.82rem; color: var(--accent); background: var(--card-bg);
                 border: 1px solid var(--border); border-radius: 4px; cursor: pointer; }
  .show-toggle:hover { background: var(--code-bg); }
  .hidden-rows { display: none; }
  .hidden-rows.visible { display: table-row-group; }

  /* ---- Numeric alignment ---- */
  .num { text-align: right; font-variant-numeric: tabular-nums; }
"""

# ---------------------------------------------------------------------------
# Unique ID counter
# ---------------------------------------------------------------------------

_id_counter = 0

def _next_id() -> str:
    global _id_counter
    _id_counter += 1
    return f'tbl{_id_counter}'


# ---------------------------------------------------------------------------
# HTML helpers
# ---------------------------------------------------------------------------

def h(s) -> str:
    """HTML-escape a value (converts to string first)."""
    return html.escape(str(s))


def priority_badge(priority: str) -> str:
    if not priority:
        return ''
    cls = {'high': 'priority-high', 'medium': 'priority-medium', 'low': 'priority-low'}.get(
        priority.lower(), ''
    )
    if cls:
        return f'<span class="badge {cls}">{h(priority)}</span>'
    return h(priority)


def render_table_with_limit(headers_html: str, rows_html: list, limit: int = 15) -> str:
    """Render a table that shows `limit` rows, with a toggle to reveal the rest."""
    if len(rows_html) <= limit:
        tbody = '<tbody>' + ''.join(rows_html) + '</tbody>'
        return f'<table>{headers_html}{tbody}</table>\n'

    tid = _next_id()
    visible = ''.join(rows_html[:limit])
    hidden = ''.join(rows_html[limit:])
    remaining = len(rows_html) - limit

    return (
        f'<table>{headers_html}'
        f'<tbody>{visible}</tbody>'
        f'<tbody id="{tid}" class="hidden-rows">{hidden}</tbody>'
        f'</table>'
        f'<span class="show-toggle" onclick="'
        f"var el=document.getElementById('{tid}');"
        f"var open=el.classList.toggle('visible');"
        f"this.textContent=open?'Show less ({remaining} hidden)':'Show {remaining} more rows';"
        f'">Show {remaining} more rows</span>\n'
    )


# ---------------------------------------------------------------------------
# Stat cards
# ---------------------------------------------------------------------------

def render_stat_cards(summary: dict) -> str:
    envs_with_spikes = summary.get('envs_with_spikes', 0)
    components_with_spikes = summary.get('components_with_spikes', 0)
    cards = [
        (envs_with_spikes, 'Environments<br>with spikes'),
    ]
    if components_with_spikes > envs_with_spikes:
        cards.append((components_with_spikes, 'Components<br>with spikes'))
    cards.extend([
        (summary.get('envs_clean', 0), 'Clean<br>environments'),
        (summary.get('envs_error', 0), 'Failed to<br>investigate'),
    ])
    # Count total unique error labels
    n_errors = len(summary.get('errors', []))
    if n_errors:
        cards.append((n_errors, 'Unique error<br>types'))

    parts = []
    for num, label in cards:
        parts.append(
            f'<div class="stat-card">'
            f'<div class="stat-num">{h(num)}</div>'
            f'<div class="stat-label">{label}</div>'
            f'</div>'
        )
    return f'<div class="stat-grid">{"".join(parts)}</div>\n'


# ---------------------------------------------------------------------------
# Global errors table (collapsible section)
# ---------------------------------------------------------------------------

def render_global_errors_section(errors: list) -> str:
    if not errors:
        return ''

    headers_html = (
        '<thead><tr>'
        '<th class="sortable" onclick="sortTable(this)">Label</th>'
        '<th class="sortable" data-type="priority" onclick="sortTable(this)">Priority</th>'
        '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Envs</th>'
        '<th>Environments</th>'
        '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Total Count</th>'
        '</tr></thead>'
    )

    rows = []
    for e in errors:
        envs_list = ', '.join(f'<code>{h(env)}</code>' for env in e.get('envs', []))
        rows.append(
            f'<tr>'
            f'<td><code>{h(e.get("label", ""))}</code></td>'
            f'<td>{priority_badge(e.get("priority", ""))}</td>'
            f'<td class="num">{h(e.get("env_count", 0))}</td>'
            f'<td>{envs_list}</td>'
            f'<td class="num">{h(e.get("total_count", 0))}</td>'
            f'</tr>'
        )

    # Count by priority for chip
    high = sum(1 for e in errors if e.get('priority', '').lower() == 'high')
    med = sum(1 for e in errors if e.get('priority', '').lower() == 'medium')
    low = len(errors) - high - med
    chips = f'<span class="chip">{len(errors)} errors</span>'
    if high:
        chips += f'<span class="chip chip-high">{high} high</span>'
    if med:
        chips += f'<span class="chip chip-warn">{med} medium</span>'

    table = render_table_with_limit(headers_html, rows)

    return (
        f'<details class="section-card" open>'
        f'<summary>All Errors — by Spread {chips}</summary>'
        f'<div class="section-content">{table}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Per-environment cards
# ---------------------------------------------------------------------------

def render_errors_table(errors: list) -> str:
    if not errors:
        return '<p>No errors found.</p>\n'

    headers_html = (
        '<thead><tr>'
        '<th class="sortable" onclick="sortTable(this)">Label</th>'
        '<th class="sortable" data-type="priority" onclick="sortTable(this)">Priority</th>'
        '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Count</th>'
        '<th>Description</th><th>Recommendation</th><th>Example Traces</th>'
        '</tr></thead>'
    )

    rows = []
    for e in errors:
        traces = ', '.join(f'<code>{h(t)}</code>' for t in e.get('example_traces', []))
        rows.append(
            f'<tr>'
            f'<td><code>{h(e.get("label", ""))}</code></td>'
            f'<td>{priority_badge(e.get("priority", ""))}</td>'
            f'<td class="num">{h(e.get("count", 0))}</td>'
            f'<td>{h(e.get("description", ""))}</td>'
            f'<td>{h(e.get("recommendation", ""))}</td>'
            f'<td>{traces}</td>'
            f'</tr>'
        )
    return render_table_with_limit(headers_html, rows, limit=10)


def render_attributes_table(attributes: dict) -> str:
    if not attributes:
        return ''
    rows = []
    for attr_name, values in attributes.items():
        top = ', '.join(f'{h(k)} ({h(v)})' for k, v in list(values.items())[:5])
        rows.append(f'<tr><td><code>{h(attr_name)}</code></td><td>{top}</td></tr>')
    return (
        '<p><strong>Attributes:</strong></p>'
        '<table>'
        '<thead><tr><th>Attribute</th><th>Top Values (count)</th></tr></thead>'
        '<tbody>' + ''.join(rows) + '</tbody>'
        '</table>\n'
    )


def env_summary_line(env_name: str, env: dict) -> str:
    """Build the summary line for an env card header with chips."""
    status = env.get('status', 'unknown')
    if status == 'no_spikes':
        return f'{h(env_name)}<span class="chip chip-ok">clean</span>'
    if status == 'error':
        return f'{h(env_name)}<span class="chip chip-high">error</span>'

    spikes = env.get('spike_count', '?')
    errors = env.get('total_errors', '?')
    component = env.get('component', '')
    duration = env.get('duration', '')

    chips = f'<span class="chip">{spikes} spike(s)</span><span class="chip">{errors} errors</span>'
    if component:
        chips += f'<span class="chip">{h(component)}</span>'
    if duration:
        chips += f'<span class="chip">{h(duration)}</span>'

    return f'{h(env_name)} {chips}'


def render_env_card(env_name: str, env: dict) -> str:
    status = env.get('status', 'unknown')
    summary_line = env_summary_line(env_name, env)

    if status in ('no_spikes', 'error'):
        note = env.get('error', 'No spikes detected.')
        return (
            f'<details class="env-card">'
            f'<summary>{summary_line}</summary>'
            f'<div class="env-content"><p>{h(note)}</p></div>'
            f'</details>\n'
        )

    parts = []

    # Meta row
    meta_items = []
    if env.get('confidence'):
        meta_items.append(f'<strong>Confidence:</strong> {h(env["confidence"])}')
    if meta_items:
        parts.append(f'<p>{" &nbsp;|&nbsp; ".join(meta_items)}</p>')

    # Root cause (show first — most important)
    if env.get('root_cause'):
        parts.append(f'<p><strong>Root cause:</strong> {h(env["root_cause"])}</p>')

    # Evidence
    evidence = env.get('evidence', [])
    if evidence:
        items = ''.join(f'<li>{h(e)}</li>' for e in evidence)
        parts.append(f'<p><strong>Evidence:</strong></p><ul>{items}</ul>')

    # Errors table
    errors = env.get('errors', [])
    if errors:
        parts.append('<p><strong>Errors:</strong></p>')
        parts.append(render_errors_table(errors))

    # Attributes
    attrs_html = render_attributes_table(env.get('attributes', {}))
    if attrs_html:
        parts.append(attrs_html)

    # Notes
    notes = env.get('notes', '')
    if notes:
        parts.append(f'<p><strong>Notes:</strong> {h(notes)}</p>')

    body = '\n'.join(parts)

    # Auto-open envs with spikes
    open_attr = ' open' if status == 'spikes' else ''
    return (
        f'<details class="env-card"{open_attr}>'
        f'<summary>{summary_line}</summary>'
        f'<div class="env-content">{body}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Main render
# ---------------------------------------------------------------------------

def render_report(data: dict, title_override: str | None = None) -> str:
    title = title_override or data.get('title', 'Kibana Investigation Report')
    summary = data.get('summary', {})
    environments = data.get('environments', {})

    meta_parts = [f'Generated: {h(data.get("generated", ""))}']
    tr = data.get('time_range', {})
    if tr:
        meta_parts.append(f'Time range: {h(tr.get("from", ""))} → {h(tr.get("to", ""))}')

    sections = []

    # --- Stat cards (always visible) ---
    sections.append(render_stat_cards(summary))

    # --- Global errors table (collapsible section, open) ---
    global_errors = summary.get('errors', [])
    sections.append(render_global_errors_section(global_errors))

    # --- Per-env cards (collapsible section) ---
    def sort_key(item):
        status = item[1].get('status', '')
        return {'spikes': 0, 'no_spikes': 1, 'error': 2}.get(status, 3)

    sorted_envs = sorted(environments.items(), key=sort_key)

    if sorted_envs:
        # Count by status for chips
        n_spikes = sum(1 for _, e in sorted_envs if e.get('status') == 'spikes')
        n_clean = sum(1 for _, e in sorted_envs if e.get('status') == 'no_spikes')
        n_error = sum(1 for _, e in sorted_envs if e.get('status') == 'error')
        chips = f'<span class="chip">{len(sorted_envs)} total</span>'
        if n_spikes:
            chips += f'<span class="chip chip-high">{n_spikes} with spikes</span>'
        if n_clean:
            chips += f'<span class="chip chip-ok">{n_clean} clean</span>'
        if n_error:
            chips += f'<span class="chip chip-warn">{n_error} errors</span>'

        env_cards = ''.join(render_env_card(name, env) for name, env in sorted_envs)
        sections.append(
            f'<details class="section-card" open>'
            f'<summary>Per-Environment Analysis {chips}</summary>'
            f'<div class="section-content">{env_cards}</div>'
            f'</details>\n'
        )

    body = ''.join(sections)
    meta_str = ' &nbsp;·&nbsp; '.join(meta_parts)
    combined_css = _CSS + _EXTRA_CSS

    return _HTML_TEMPLATE.format(
        title=h(title),
        css=combined_css,
        meta=meta_str,
        body=body,
    )


def main():
    parser = argparse.ArgumentParser(description='Render investigation JSON report to HTML')
    parser.add_argument('--input', required=True, help='Input JSON file')
    parser.add_argument('--output', required=True, help='Output HTML file')
    parser.add_argument('--title', help='Override report title')
    args = parser.parse_args()

    with open(args.input, encoding='utf-8') as f:
        data = json.load(f)

    html_out = render_report(data, title_override=args.title)

    with open(args.output, 'w', encoding='utf-8') as f:
        f.write(html_out)

    print(f'HTML report written to: {args.output}')


if __name__ == '__main__':
    main()
