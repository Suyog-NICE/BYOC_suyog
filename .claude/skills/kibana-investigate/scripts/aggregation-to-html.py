#!/usr/bin/env python3
"""Render a consolidated aggregation-report.json (from aggregation-to-json.py) to HTML.

Dashboard-style report with collapsible sections, truncated tables with "show more",
bar charts, cross-env matrices, and per-environment breakdown cards.  All sections
are wrapped in <details> so the report stays manageable even with hundreds of values.

Uses the shared CSS/template from _report_template.py (same as json-to-html.py).

Usage:
    python3 aggregation-to-html.py --input aggregation-report.json --output report.html
    python3 aggregation-to-html.py --input aggregation-report.json --title "Chat Usage" --output report.html
"""

import argparse
import html as html_mod
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _report_template import _CSS, _HTML_TEMPLATE  # noqa: E402

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

TABLE_INITIAL_ROWS = 15       # show this many rows before "show more"
BAR_CHART_MAX_VALUES = 15     # only draw bar chart if ≤ this many values
MATRIX_MAX_VALUES = 30        # only draw cross-env matrix if ≤ this many values
MATRIX_MAX_ENVS = 20          # only draw matrix if ≤ this many environments

# ---------------------------------------------------------------------------
# Extra CSS for aggregation dashboard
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

  /* ---- Sub-sections inside section cards ---- */
  details.sub-card {
    border: 1px solid var(--border);
    border-left: 3px solid var(--accent);
    border-radius: 0 6px 6px 0;
    margin: 0.6rem 0;
  }
  details.sub-card > summary {
    background: var(--card-bg);
    padding: 0.5rem 0.75rem;
    cursor: pointer; user-select: none;
    font-weight: 600; font-size: 0.95rem;
    list-style: none;
    display: flex; align-items: center; gap: 0.5rem;
    border-radius: 0 5px 5px 0;
  }
  details.sub-card[open] > summary {
    border-radius: 0 5px 0 0;
    border-bottom: 1px solid var(--border);
  }
  details.sub-card > summary::-webkit-details-marker { display: none; }
  details.sub-card > summary::marker { display: none; }
  details.sub-card > summary::before {
    content: "▶"; display: inline-block; font-size: 0.55em;
    color: var(--accent); transition: transform 0.15s ease; flex-shrink: 0;
  }
  details.sub-card[open] > summary::before { transform: rotate(90deg); }
  .sub-content { padding: 0.5rem 0.75rem 0.75rem; }

  /* ---- Bar chart ---- */
  .bar-chart { margin: 0.75rem 0 1rem; }
  .bar-row { display: flex; align-items: center; gap: 0.5rem; margin: 0.25rem 0; font-size: 0.85em; }
  .bar-label { min-width: 120px; max-width: 180px; overflow: hidden; text-overflow: ellipsis;
               white-space: nowrap; font-family: "SF Mono","Fira Code",Consolas,monospace; }
  .bar-track { flex: 1; height: 20px; background: var(--code-bg); border-radius: 3px; overflow: hidden; }
  .bar-fill { height: 100%; border-radius: 3px; min-width: 2px; }
  .bar-pct { min-width: 50px; text-align: right; color: var(--muted); font-size: 0.85em; }
  .bar-count { min-width: 80px; text-align: right; color: var(--muted); font-size: 0.85em;
               font-variant-numeric: tabular-nums; }
  .bar-seg-0 { background: var(--accent); }
  .bar-seg-1 { background: var(--green); }
  .bar-seg-2 { background: #a855f7; }
  .bar-seg-3 { background: var(--yellow); }
  .bar-seg-4 { background: #ec4899; }
  .bar-seg-5 { background: #14b8a6; }
  .bar-seg-6 { background: #f97316; }
  .bar-seg-7 { background: #8b5cf6; }

  /* ---- Cross-env matrix ---- */
  .matrix-wrap { overflow-x: auto; margin: 0.75rem 0; }
  .matrix-wrap table { font-size: 0.8em; }
  .matrix-wrap td, .matrix-wrap th { white-space: nowrap; padding: 0.3rem 0.5rem; }
  .matrix-wrap th { position: sticky; top: 0; background: var(--bg); }
  .cell-zero { color: var(--border); }

  /* ---- Show more / less ---- */
  .show-toggle { display: inline-block; margin: 0.5rem 0; padding: 0.3rem 0.8rem;
                 font-size: 0.82rem; color: var(--accent); background: var(--card-bg);
                 border: 1px solid var(--border); border-radius: 4px; cursor: pointer; }
  .show-toggle:hover { background: var(--code-bg); }
  .hidden-rows { display: none; }
  .hidden-rows.visible { display: table-row-group; }

  /* ---- Change badges ---- */
  .chg-up   { color: var(--red); font-size: 0.82em; }
  .chg-down { color: var(--green); font-size: 0.82em; }
  .chg-flat { color: var(--muted); font-size: 0.82em; }

  /* ---- Summary chips in section headers ---- */
  .chip { display: inline-block; padding: 0.1em 0.5em; border-radius: 4px;
          font-size: 0.75em; font-weight: 400; margin-left: 0.5rem;
          background: var(--code-bg); color: var(--muted); }

  /* ---- Numeric alignment ---- */
  .num { text-align: right; font-variant-numeric: tabular-nums; }
"""

# ---------------------------------------------------------------------------
# Unique ID counter for toggles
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
    return html_mod.escape(str(s))

def fmt(n) -> str:
    if isinstance(n, float):
        return f'{n:,.1f}'
    return f'{n:,}'

def change_badge(pct) -> str:
    if pct is None:
        return ''
    if pct > 0:
        return f'<span class="chg-up">+{pct:.1f}%</span>'
    if pct < 0:
        return f'<span class="chg-down">{pct:.1f}%</span>'
    return '<span class="chg-flat">0%</span>'


# ---------------------------------------------------------------------------
# Stat cards
# ---------------------------------------------------------------------------

def render_stat_cards(data: dict) -> str:
    totals = data.get('global_totals', {})
    hours = data.get('time_range_hours', 0)
    envs = data.get('environments', {})
    active = sum(1 for e in envs.values() if e.get('total_events', 0) > 0)

    cards = [
        (fmt(totals.get('total_events', 0)), 'Total<br>Events'),
        (f'{active} / {totals.get("env_count", 0)}', 'Active<br>Environments'),
        (totals.get('attribute_count', 0), 'Attributes'),
        (fmt(totals.get('unique_values_count', 0)), 'Unique<br>Values'),
        (f'{hours}h', 'Time<br>Range'),
    ]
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
# Sortable table with show-more toggle
# ---------------------------------------------------------------------------

def render_table_with_limit(headers: list, rows_html: list, limit: int = TABLE_INITIAL_ROWS) -> str:
    """Render a table that shows `limit` rows, with a toggle to reveal the rest."""
    thead = '<thead><tr>' + ''.join(headers) + '</tr></thead>'

    if len(rows_html) <= limit:
        tbody = '<tbody>' + ''.join(rows_html) + '</tbody>'
        return f'<table>{thead}{tbody}</table>\n'

    tid = _next_id()
    visible = ''.join(rows_html[:limit])
    hidden = ''.join(rows_html[limit:])
    remaining = len(rows_html) - limit

    return (
        f'<table>{thead}'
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
# Bar chart
# ---------------------------------------------------------------------------

def render_bar_chart(rows: list) -> str:
    if not rows or len(rows) > BAR_CHART_MAX_VALUES:
        return ''
    parts = ['<div class="bar-chart">']
    for idx, row in enumerate(rows):
        label = h(str(row.get('value', '')))
        pct = row.get('pct', 0)
        count = fmt(row.get('current', 0))
        seg = f'bar-seg-{idx % 8}'
        # Ensure very small values still show a sliver
        width = max(pct, 0.3) if pct > 0 else 0
        parts.append(
            f'<div class="bar-row">'
            f'<span class="bar-label" title="{label}">{label}</span>'
            f'<div class="bar-track"><div class="bar-fill {seg}" style="width:{width}%"></div></div>'
            f'<span class="bar-count">{count}</span>'
            f'<span class="bar-pct">{pct}%</span>'
            f'</div>'
        )
    parts.append('</div>')
    return '\n'.join(parts) + '\n'


# ---------------------------------------------------------------------------
# Global attribute section (one collapsible sub-card per attribute)
# ---------------------------------------------------------------------------

def render_global_attribute(attr_name: str, rows: list, with_cmp: bool) -> str:
    n_values = len(rows)
    total = sum(r.get('current', 0) for r in rows)
    summary_extra = f'<span class="chip">{n_values} values</span><span class="chip">{fmt(total)} events</span>'

    # Table
    if with_cmp:
        headers = [
            '<th class="sortable" onclick="sortTable(this)">Value</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Current</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Previous</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Change</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">%</th>',
        ]
    else:
        headers = [
            '<th class="sortable" onclick="sortTable(this)">Value</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Count</th>',
            '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">%</th>',
        ]

    table_rows = []
    for r in rows:
        val = h(str(r.get('value', '')))
        cur = fmt(r.get('current', 0))
        pct = r.get('pct', 0)
        if with_cmp:
            prev = fmt(r.get('previous', 0)) if 'previous' in r else '<span class="cell-zero">-</span>'
            chg = change_badge(r.get('change_pct'))
            table_rows.append(
                f'<tr><td><code>{val}</code></td>'
                f'<td class="num">{cur}</td><td class="num">{prev}</td>'
                f'<td class="num">{chg}</td><td class="num">{pct}%</td></tr>'
            )
        else:
            table_rows.append(
                f'<tr><td><code>{val}</code></td>'
                f'<td class="num">{cur}</td><td class="num">{pct}%</td></tr>'
            )

    content_parts = []

    # Bar chart first (visual, compact)
    chart = render_bar_chart(rows)
    if chart:
        content_parts.append(chart)

    # Table with truncation
    content_parts.append(render_table_with_limit(headers, table_rows))

    content = ''.join(content_parts)

    # Open by default if few values, collapsed if many
    open_attr = ' open' if n_values <= BAR_CHART_MAX_VALUES else ''

    return (
        f'<details class="sub-card"{open_attr}>'
        f'<summary>{h(attr_name)} {summary_extra}</summary>'
        f'<div class="sub-content">{content}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Cross-env matrix
# ---------------------------------------------------------------------------

def render_matrix(attr_name: str, global_rows: list, environments: dict) -> str:
    if len(global_rows) > MATRIX_MAX_VALUES:
        return ''
    # Filter to envs with data
    active_envs = [
        (name, env) for name, env in sorted(environments.items())
        if env.get('total_events', 0) > 0
    ]
    if not active_envs or len(active_envs) > MATRIX_MAX_ENVS:
        return ''

    values = [r.get('value', '') for r in global_rows]

    # Build lookup
    env_maps = {}
    for name, env in active_envs:
        entries = env.get('attributes', {}).get(attr_name, [])
        env_maps[name] = {e.get('value', ''): e.get('current', 0) for e in entries}

    # Short env names
    def short_name(n):
        return n.replace('ic-', '').replace('be-', '').replace('sov-', 's-').replace('-prod', '')

    # Header
    env_headers = ''.join(
        f'<th class="sortable num" data-type="numeric" onclick="sortTable(this)" '
        f'title="{h(name)}">{h(short_name(name))}</th>'
        for name, _ in active_envs
    )
    header = f'<thead><tr><th>Value</th>{env_headers}<th class="num">Total</th></tr></thead>'

    # Rows
    tbody_rows = []
    for val in values:
        cells = []
        row_total = 0
        for name, _ in active_envs:
            count = env_maps[name].get(val, 0)
            row_total += count
            if count:
                cells.append(f'<td class="num">{fmt(count)}</td>')
            else:
                cells.append('<td class="cell-zero">-</td>')
        tbody_rows.append(
            f'<tr><td><code>{h(val)}</code></td>'
            f'{"".join(cells)}'
            f'<td class="num"><strong>{fmt(row_total)}</strong></td></tr>'
        )

    table = (
        f'<div class="matrix-wrap">'
        f'<table>{header}<tbody>{"".join(tbody_rows)}</tbody></table>'
        f'</div>'
    )

    n_vals = len(values)
    n_envs = len(active_envs)
    return (
        f'<details class="sub-card">'
        f'<summary>{h(attr_name)} matrix'
        f'<span class="chip">{n_vals} values x {n_envs} envs</span></summary>'
        f'<div class="sub-content">{table}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Per-environment card
# ---------------------------------------------------------------------------

def render_env_card(env_name: str, env: dict, with_cmp: bool) -> str:
    total = env.get('total_events', 0)
    pct = env.get('pct_of_global', 0)
    attrs = env.get('attributes', {})

    # Summary line
    summary = (
        f'{h(env_name)}'
        f'<span class="chip">{fmt(total)} events</span>'
        f'<span class="chip">{pct}% of global</span>'
    )

    parts = []
    for attr_name, entries in attrs.items():
        if not entries:
            continue

        if with_cmp:
            headers = [
                '<th class="sortable" onclick="sortTable(this)">Value</th>',
                '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Current</th>',
                '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Previous</th>',
                '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Change</th>',
            ]
        else:
            headers = [
                '<th class="sortable" onclick="sortTable(this)">Value</th>',
                '<th class="sortable num" data-type="numeric" onclick="sortTable(this)">Count</th>',
            ]

        table_rows = []
        for entry in entries:
            val = h(str(entry.get('value', '')))
            cur = fmt(entry.get('current', 0))
            if with_cmp:
                prev = fmt(entry.get('previous', 0)) if 'previous' in entry else '<span class="cell-zero">-</span>'
                chg = change_badge(entry.get('change_pct'))
                table_rows.append(
                    f'<tr><td><code>{val}</code></td>'
                    f'<td class="num">{cur}</td><td class="num">{prev}</td>'
                    f'<td class="num">{chg}</td></tr>'
                )
            else:
                table_rows.append(f'<tr><td><code>{val}</code></td><td class="num">{cur}</td></tr>')

        n = len(entries)
        parts.append(f'<p><strong>{h(attr_name)}</strong> <span class="chip">{n} values</span></p>')
        parts.append(render_table_with_limit(headers, table_rows, limit=10))

    if not parts:
        parts.append('<p style="color:var(--muted)">No data for this environment.</p>')

    body = '\n'.join(parts)
    return (
        f'<details class="env-card">'
        f'<summary>{summary}</summary>'
        f'<div class="env-content">{body}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Main render
# ---------------------------------------------------------------------------

def render_report(data: dict, title_override: str | None = None) -> str:
    title = title_override or data.get('title', 'Attribute Aggregation Report')
    with_cmp = data.get('compared_with_7d_prior', False)
    global_attrs = data.get('global_attributes', {})
    environments = data.get('environments', {})

    meta_parts = [f'Generated: {h(data.get("generated", ""))}']
    meta_parts.append(f'Time range: {h(data.get("time_range_hours", "?"))}h')
    if with_cmp:
        meta_parts.append('Compared with 7-day prior period')

    sections = []

    # --- Stat cards (always visible) ---
    sections.append(render_stat_cards(data))

    # --- Global Attributes (collapsible section, open by default) ---
    if global_attrs:
        attr_parts = []
        for attr_name, rows in global_attrs.items():
            attr_parts.append(render_global_attribute(attr_name, rows, with_cmp))

        n_attrs = len(global_attrs)
        sections.append(
            f'<details class="section-card" open>'
            f'<summary>Global Attribute Breakdown'
            f'<span class="chip">{n_attrs} attributes</span></summary>'
            f'<div class="section-content">{"".join(attr_parts)}</div>'
            f'</details>\n'
        )

    # --- Cross-env Matrices (collapsible section) ---
    matrix_parts = []
    for attr_name, rows in global_attrs.items():
        m = render_matrix(attr_name, rows, environments)
        if m:
            matrix_parts.append(m)

    if matrix_parts:
        sections.append(
            f'<details class="section-card">'
            f'<summary>Cross-Environment Matrices'
            f'<span class="chip">{len(matrix_parts)} matrices</span></summary>'
            f'<div class="section-content">{"".join(matrix_parts)}</div>'
            f'</details>\n'
        )

    # --- Per-environment Breakdown (collapsible section) ---
    if environments:
        sorted_envs = sorted(
            environments.items(),
            key=lambda item: item[1].get('total_events', 0),
            reverse=True,
        )
        env_parts = []
        active_count = 0
        for env_name, env in sorted_envs:
            if env.get('total_events', 0) > 0:
                active_count += 1
            env_parts.append(render_env_card(env_name, env, with_cmp))

        sections.append(
            f'<details class="section-card">'
            f'<summary>Per-Environment Breakdown'
            f'<span class="chip">{active_count} active / {len(sorted_envs)} total</span></summary>'
            f'<div class="section-content">{"".join(env_parts)}</div>'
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
    parser = argparse.ArgumentParser(
        description='Render consolidated aggregation-report.json to dashboard HTML'
    )
    parser.add_argument('--input', required=True, help='Input aggregation-report.json file')
    parser.add_argument('--output', required=True, help='Output HTML file path')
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
