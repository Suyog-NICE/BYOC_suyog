#!/usr/bin/env python3
"""Compare two JSON investigation reports and generate a diff HTML.

Identifies new environments with spikes, resolved environments, new error types,
resolved error types, and continuing errors between two investigation runs.

Uses the same CSS as json-to-html.py.

Usage:
    python3 diff-reports.py \\
        --report-a report-a.json --label-a "Baseline 24h (08:57 UTC)" \\
        --report-b report-b.json --label-b "Latest 48h (09:24 UTC)" \\
        --output diff.html
"""

import argparse
import html
import json
from datetime import datetime, timezone

PRIORITY_ORDER = {"high": 0, "medium": 1, "low": 2}

# ---------------------------------------------------------------------------
# CSS — same base as json-to-html.py plus diff-specific extras
# ---------------------------------------------------------------------------

_CSS = """\
  :root {
    --bg: #fff; --fg: #1a1a1a; --muted: #666; --border: #e2e8f0; --accent: #2563eb;
    --code-bg: #f1f5f9; --table-stripe: #f8fafc; --card-bg: #f8fafc;
    --green: #16a34a; --green-bg: #dcfce7; --green-fg: #166534;
    --red: #dc2626; --red-bg: #fee2e2; --red-fg: #991b1b;
    --yellow: #d97706; --yellow-bg: #fef3c7; --yellow-fg: #92400e;
  }
  @media (prefers-color-scheme: dark) {
    :root {
      --bg: #0f172a; --fg: #e2e8f0; --muted: #94a3b8; --border: #1e293b; --accent: #60a5fa;
      --code-bg: #1e293b; --table-stripe: #1e293b; --card-bg: #1e293b;
      --green: #4ade80; --green-bg: #14532d; --green-fg: #86efac;
      --red: #f87171; --red-bg: #7f1d1d; --red-fg: #fca5a5;
      --yellow: #fbbf24; --yellow-bg: #78350f; --yellow-fg: #fde68a;
    }
  }
  * { margin: 0; padding: 0; box-sizing: border-box; }
  body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
         background: var(--bg); color: var(--fg); line-height: 1.6; padding: 2rem;
         max-width: 1200px; margin: 0 auto; }
  h1 { font-size: 1.8rem; margin: 1.5rem 0 0.5rem; border-bottom: 2px solid var(--accent); padding-bottom: 0.4rem; }
  h2 { font-size: 1.35rem; margin: 2rem 0 0.75rem; color: var(--accent); }
  h3 { font-size: 1.05rem; margin: 0; font-weight: 600; }
  p { margin: 0.5rem 0; }
  hr { border: none; border-top: 2px solid var(--border); margin: 2rem 0; }
  code { background: var(--code-bg); padding: 0.15em 0.4em; border-radius: 3px;
         font-size: 0.88em; font-family: "SF Mono", "Fira Code", Consolas, monospace; }
  pre { background: var(--code-bg); padding: 1rem; border-radius: 6px; overflow-x: auto; margin: 0.8rem 0; }
  pre code { background: none; padding: 0; }
  table { width: 100%; border-collapse: collapse; margin: 0.75rem 0; font-size: 0.92em; }
  th { padding: 0.5rem 0.75rem; text-align: left; border-bottom: 2px solid var(--border);
       font-weight: 600; white-space: nowrap; }
  td { padding: 0.45rem 0.75rem; border-bottom: 1px solid var(--border); vertical-align: top; }
  tbody tr:nth-child(even) { background: var(--table-stripe); }
  ul { margin: 0.4rem 0 0.4rem 1.4rem; }
  li { margin: 0.2rem 0; }
  strong { font-weight: 600; }
  .meta { color: var(--muted); font-size: 0.85rem; margin-bottom: 1.5rem; }
  .badge { display: inline-block; padding: 0.15em 0.55em; border-radius: 999px;
           font-size: 0.8em; font-weight: 700; white-space: nowrap; }
  .priority-high   { background: var(--red-bg);    color: var(--red-fg); }
  .priority-medium { background: var(--yellow-bg); color: var(--yellow-fg); }
  .priority-low    { background: var(--green-bg);  color: var(--green-fg); }
  details.env-card {
    border: 1px solid var(--border);
    border-left: 4px solid var(--accent);
    border-radius: 0 8px 8px 0;
    margin: 1rem 0;
  }
  details.env-card > summary {
    background: var(--card-bg);
    padding: 0.7rem 1rem;
    cursor: pointer;
    user-select: none;
    font-weight: 600;
    font-size: 1rem;
    list-style: none;
    display: flex;
    align-items: center;
    gap: 0.5rem;
    border-radius: 0 7px 7px 0;
  }
  details.env-card[open] > summary {
    border-radius: 0 7px 0 0;
    border-bottom: 1px solid var(--border);
  }
  details.env-card > summary::-webkit-details-marker { display: none; }
  details.env-card > summary::marker { display: none; }
  details.env-card > summary::before {
    content: "▶";
    display: inline-block;
    font-size: 0.65em;
    color: var(--accent);
    transition: transform 0.15s ease;
    flex-shrink: 0;
  }
  details.env-card[open] > summary::before { transform: rotate(90deg); }
  .env-content { padding: 0.75rem 1rem 1rem; }
  .env-content table { margin-top: 0.5rem; }
  .env-content p { margin: 0.3rem 0; }
  /* Stat cards */
  .stat-grid { display: flex; gap: 1rem; margin: 1.5rem 0; flex-wrap: wrap; }
  .stat-card { background: var(--card-bg); border: 1px solid var(--border); border-radius: 8px;
               padding: 1.25rem 1.5rem; min-width: 140px; text-align: center; }
  .stat-num { font-size: 2rem; font-weight: 700; line-height: 1; margin-bottom: 0.3rem; color: var(--accent); }
  .stat-label { font-size: 0.78rem; color: var(--muted); text-transform: uppercase; letter-spacing: 0.04em; }
  .stat-card.new .stat-num  { color: var(--red); }
  .stat-card.warn .stat-num { color: var(--yellow); }
  .stat-card.ok .stat-num   { color: var(--green); }
  /* Notice box */
  .notice { background: var(--yellow-bg); border: 1px solid var(--yellow);
            border-left: 3px solid var(--yellow); border-radius: 0 6px 6px 0;
            padding: 0.75rem 1rem; font-size: 0.875rem; color: var(--yellow-fg); margin: 1rem 0; }
  /* Clean env tags */
  .clean-grid { display: flex; flex-wrap: wrap; gap: 0.5rem; margin-top: 0.5rem; }
  .clean-tag { background: var(--green-bg); color: var(--green-fg); border: 1px solid var(--green);
               border-radius: 6px; padding: 3px 10px; font-size: 0.82rem; font-family: monospace; }
  /* Diff-specific section heading color overrides */
  .section-new  h2 { color: var(--red); }
  .section-warn h2 { color: var(--yellow); }
  .section-ok   h2 { color: var(--green); }
"""

_HTML_TEMPLATE = """\
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
{css}
</style>
</head>
<body>
<h1>{title}</h1>
<div class="meta">Generated: {generated}</div>
{body}
</body>
</html>
"""

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def h(s) -> str:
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


def error_labels(env: dict) -> set:
    return {e.get('label', '') for e in env.get('errors', []) if e.get('label')}


def get_error(env: dict, label: str) -> dict:
    for e in env.get('errors', []):
        if e.get('label') == label:
            return e
    return {}


def is_spiking(env: dict) -> bool:
    return env.get('status') == 'spikes'


# ---------------------------------------------------------------------------
# Diff computation
# ---------------------------------------------------------------------------

def compute_diff(report_a: dict, report_b: dict) -> dict:
    envs_a = report_a.get('environments', {})
    envs_b = report_b.get('environments', {})

    all_envs = set(envs_a) | set(envs_b)

    new_envs = []         # had no spikes in A, has spikes in B
    resolved_envs = []    # had spikes in A, no spikes in B
    new_errors = {}       # env → list of new error dicts
    resolved_errors = {}  # env → list of resolved error labels
    continuing = {}       # env → list of continuing error dicts (with spread change info)
    clean_envs = []       # no spikes in either

    for env_name in sorted(all_envs):
        env_a = envs_a.get(env_name, {})
        env_b = envs_b.get(env_name, {})

        a_spiking = is_spiking(env_a)
        b_spiking = is_spiking(env_b)

        if not a_spiking and not b_spiking:
            clean_envs.append(env_name)
            continue

        if not a_spiking and b_spiking:
            new_envs.append({'name': env_name, 'env': env_b})
            continue

        if a_spiking and not b_spiking:
            resolved_envs.append({'name': env_name, 'env': env_a})
            continue

        # Both spiking — compare error labels
        labels_a = error_labels(env_a)
        labels_b = error_labels(env_b)

        added = labels_b - labels_a
        removed = labels_a - labels_b
        common = labels_a & labels_b

        if added:
            new_errors[env_name] = [get_error(env_b, lbl) for lbl in sorted(added)]
        if removed:
            resolved_errors[env_name] = sorted(removed)
        if common:
            continuing[env_name] = [get_error(env_b, lbl) for lbl in sorted(common)]

    # Cross-env spread changes for continuing errors (using summary)
    summary_a = {e['label']: e for e in report_a.get('summary', {}).get('errors', [])}
    summary_b = {e['label']: e for e in report_b.get('summary', {}).get('errors', [])}

    return {
        'new_envs': new_envs,
        'resolved_envs': resolved_envs,
        'new_errors': new_errors,
        'resolved_errors': resolved_errors,
        'continuing': continuing,
        'clean_envs': clean_envs,
        'summary_a': summary_a,
        'summary_b': summary_b,
    }


# ---------------------------------------------------------------------------
# HTML rendering
# ---------------------------------------------------------------------------

def _base_env(composite_key: str) -> str:
    """Extract the base environment name from a composite 'env / component' key."""
    return composite_key.split(' / ')[0].strip()


def render_stat_cards(diff: dict, report_a: dict, report_b: dict) -> str:
    # Count unique base environments, not composite keys
    new_base_envs = {_base_env(item['name']) for item in diff['new_envs']}
    new_env_count = len(new_base_envs)
    new_component_count = len(diff['new_envs'])
    new_err_count = sum(len(v) for v in diff['new_errors'].values())
    cont_count = sum(len(v) for v in diff['continuing'].values())
    resolved_count = (
        len(diff['resolved_envs']) +
        sum(len(v) for v in diff['resolved_errors'].values())
    )
    cards = [
        (new_env_count, 'New envs<br>with spikes', 'new'),
    ]
    if new_component_count > new_env_count:
        cards.append((new_component_count, 'New components<br>with spikes', 'new'))
    cards.extend([
        (new_err_count, 'New error<br>types', 'warn'),
        (cont_count, 'Continuing<br>errors', ''),
        (resolved_count, 'Resolved', 'ok'),
    ])
    parts = []
    for num, label, cls in cards:
        cls_attr = f' class="stat-card {cls}"' if cls else ' class="stat-card"'
        parts.append(
            f'<div{cls_attr}>'
            f'<div class="stat-num">{h(num)}</div>'
            f'<div class="stat-label">{label}</div>'
            f'</div>'
        )
    return f'<div class="stat-grid">{"".join(parts)}</div>\n'


def render_reports_table(label_a: str, label_b: str, report_a: dict, report_b: dict) -> str:
    def tr_val(trdata):
        if not trdata:
            return '—'
        return f'{h(trdata.get("from", ""))} → {h(trdata.get("to", ""))}'

    rows = [
        ('Label', h(label_a), h(label_b)),
        ('Title', h(report_a.get('title', '—')), h(report_b.get('title', '—'))),
        ('Generated', h(report_a.get('generated', '—')), h(report_b.get('generated', '—'))),
        ('Time range', tr_val(report_a.get('time_range')), tr_val(report_b.get('time_range'))),
        ('Envs with spikes',
         h(report_a.get('summary', {}).get('envs_with_spikes', '—')),
         h(report_b.get('summary', {}).get('envs_with_spikes', '—'))),
    ]
    tbody = ''.join(
        f'<tr><td><strong>{field}</strong></td><td>{a}</td><td>{b}</td></tr>'
        for field, a, b in rows
    )
    return (
        '<table>'
        f'<thead><tr><th></th><th>Report A — {h(label_a)}</th><th>Report B — {h(label_b)}</th></tr></thead>'
        f'<tbody>{tbody}</tbody>'
        '</table>\n'
    )


def render_error_rows(errors: list, diff: dict, highlight_new: bool = False) -> str:
    rows = []
    for e in errors:
        label = e.get('label', '')
        spread_a = diff['summary_a'].get(label, {}).get('env_count', 0)
        spread_b = diff['summary_b'].get(label, {}).get('env_count', 0)
        spread = f'{h(spread_b)} env(s)'
        if spread_a and spread_b and spread_b != spread_a:
            arrow = '↑' if spread_b > spread_a else '↓'
            spread += f' <span style="color:var(--{"red" if spread_b > spread_a else "green"})">{arrow} from {h(spread_a)}</span>'
        label_html = f'<code>{h(label)}</code>'
        rows.append(
            f'<tr>'
            f'<td>{label_html}</td>'
            f'<td>{priority_badge(e.get("priority", ""))}</td>'
            f'<td>{h(e.get("count", 0))}</td>'
            f'<td>{h(e.get("description", ""))}</td>'
            f'<td>{spread}</td>'
            f'<td>{h(e.get("recommendation", ""))}</td>'
            f'</tr>'
        )
    return ''.join(rows)


def render_error_table(errors: list, diff: dict, highlight_new: bool = False) -> str:
    if not errors:
        return ''
    rows_html = render_error_rows(errors, diff, highlight_new)
    return (
        '<table>'
        '<thead><tr>'
        '<th>Label</th><th>Priority</th><th>Count</th>'
        '<th>Description</th><th>Spread (B)</th><th>Recommendation</th>'
        '</tr></thead>'
        f'<tbody>{rows_html}</tbody>'
        '</table>\n'
    )


def render_env_card(env_name: str, env: dict, errors_override: list | None = None,
                    extra_note: str = '', diff: dict | None = None) -> str:
    status = env.get('status', 'unknown')
    errors = errors_override if errors_override is not None else env.get('errors', [])

    meta_parts = []
    if env.get('spike_count'):
        meta_parts.append(f'{h(env["spike_count"])} spike(s)')
    if env.get('total_errors'):
        meta_parts.append(f'{h(env["total_errors"])} errors')
    if env.get('duration'):
        meta_parts.append(h(env['duration']))
    if env.get('component'):
        meta_parts.append(f'<code>{h(env["component"])}</code>')

    summary = ' · '.join(meta_parts) if meta_parts else status
    title = f'{h(env_name)} — {summary}'

    body_parts = []
    if extra_note:
        body_parts.append(f'<p>{extra_note}</p>')
    if errors and diff is not None:
        body_parts.append(render_error_table(errors, diff))
    elif errors:
        # simple table without spread
        rows = ''.join(
            f'<tr><td><code>{h(e.get("label",""))}</code></td>'
            f'<td>{priority_badge(e.get("priority",""))}</td>'
            f'<td>{h(e.get("count",0))}</td>'
            f'<td>{h(e.get("description",""))}</td></tr>'
            for e in errors
        )
        body_parts.append(
            '<table><thead><tr><th>Label</th><th>Priority</th><th>Count</th><th>Description</th></tr></thead>'
            f'<tbody>{rows}</tbody></table>'
        )

    body = '\n'.join(body_parts) or '<p>No details available.</p>'
    return (
        f'<details class="env-card">'
        f'<summary>{title}</summary>'
        f'<div class="env-content">{body}</div>'
        f'</details>\n'
    )


# ---------------------------------------------------------------------------
# Full report render
# ---------------------------------------------------------------------------

def render_diff(
    report_a: dict, label_a: str,
    report_b: dict, label_b: str,
) -> str:
    diff = compute_diff(report_a, report_b)
    generated = datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M:%S UTC')
    title = 'Error Diff Analysis'

    sections = []

    # Stat cards
    sections.append(render_stat_cards(diff, report_a, report_b))

    # Reports compared
    sections.append('<h2>Reports Compared</h2>\n')
    sections.append(render_reports_table(label_a, label_b, report_a, report_b))

    # Time window notice if different
    tr_a = report_a.get('time_range', {})
    tr_b = report_b.get('time_range', {})
    if tr_a and tr_b and tr_a != tr_b:
        sections.append(
            '<div class="notice">'
            '<strong>Note:</strong> The two reports cover different time windows. '
            'Raw error counts in Report B may be higher due to the extended window — '
            'focus on <strong>qualitative changes</strong>: new error types, new environments, resolved issues.'
            '</div>\n'
        )

    sections.append('<hr>\n')

    # New environments
    if diff['new_envs']:
        new_base = {_base_env(item['name']) for item in diff['new_envs']}
        new_comp = len(diff['new_envs'])
        if new_comp > len(new_base):
            heading = f'New Environments with Spikes ({len(new_base)} env, {new_comp} components)'
        else:
            heading = 'New Environments with Spikes'
        sections.append('<section class="section-new">\n')
        sections.append(f'<h2>{heading}</h2>\n')
        sections.append(
            '<p style="font-size:0.87rem;color:var(--muted);margin-bottom:1rem;">'
            'Environments that had no spikes in Report A but showed spikes in Report B.</p>\n'
        )
        for item in diff['new_envs']:
            sections.append(render_env_card(item['name'], item['env'], diff=diff))
        sections.append('</section>\n')
    else:
        sections.append('<section class="section-new">\n')
        sections.append('<h2>New Environments with Spikes</h2>\n')
        sections.append('<p style="color:var(--muted);">None — no new environments appeared.</p>\n')
        sections.append('</section>\n')

    sections.append('<hr>\n')

    # New error types in existing envs
    if diff['new_errors']:
        sections.append('<section class="section-warn">\n')
        sections.append('<h2>New Error Types in Existing Environments</h2>\n')
        sections.append(
            '<p style="font-size:0.87rem;color:var(--muted);margin-bottom:1rem;">'
            'Environments present in both reports, with error patterns not seen in Report A.</p>\n'
        )
        for env_name, errors in sorted(diff['new_errors'].items()):
            env = report_b.get('environments', {}).get(env_name, {})
            sections.append(render_env_card(env_name, env, errors_override=errors, diff=diff))
        sections.append('</section>\n')
        sections.append('<hr>\n')

    # Resolved errors
    all_resolved = bool(diff['resolved_envs'] or diff['resolved_errors'])
    if all_resolved:
        sections.append('<section class="section-ok">\n')
        sections.append('<h2>Resolved</h2>\n')
        for item in diff['resolved_envs']:
            sections.append(render_env_card(
                item['name'], item['env'],
                extra_note='Environment had spikes in Report A but not in Report B.',
                diff=diff,
            ))
        for env_name, labels in sorted(diff['resolved_errors'].items()):
            env = report_a.get('environments', {}).get(env_name, {})
            resolved_errs = [get_error(env, lbl) or {'label': lbl} for lbl in labels]
            sections.append(render_env_card(
                env_name, env, errors_override=resolved_errs,
                extra_note='These error types appeared in Report A but not in Report B.',
                diff=diff,
            ))
        sections.append('</section>\n')
        sections.append('<hr>\n')

    # Continuing errors
    if diff['continuing']:
        sections.append('<h2>Continuing Errors — Unresolved</h2>\n')
        sections.append(
            '<p style="font-size:0.87rem;color:var(--muted);margin-bottom:1rem;">'
            'Same error patterns present in both reports.</p>\n'
        )
        for env_name, errors in sorted(diff['continuing'].items()):
            env = report_b.get('environments', {}).get(env_name, {})
            sections.append(render_env_card(env_name, env, errors_override=errors, diff=diff))
        sections.append('<hr>\n')

    # Clean environments
    clean = diff['clean_envs']
    if clean:
        sections.append('<section class="section-ok">\n')
        sections.append('<h2>Clean — No Spikes in Either Report</h2>\n')
        tags = ''.join(f'<span class="clean-tag">{h(e)}</span>' for e in clean)
        sections.append(f'<div class="clean-grid">{tags}</div>\n')
        sections.append('</section>\n')

    body = ''.join(sections)

    return _HTML_TEMPLATE.format(
        title=h(title),
        css=_CSS,
        generated=h(generated),
        body=body,
    )


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description='Diff two JSON investigation reports → HTML')
    parser.add_argument('--report-a', required=True, help='Baseline report JSON')
    parser.add_argument('--label-a', default='Report A', help='Label for report A')
    parser.add_argument('--report-b', required=True, help='Latest report JSON')
    parser.add_argument('--label-b', default='Report B', help='Label for report B')
    parser.add_argument('--output', required=True, help='Output HTML file')
    args = parser.parse_args()

    with open(args.report_a, encoding='utf-8') as f:
        report_a = json.load(f)
    with open(args.report_b, encoding='utf-8') as f:
        report_b = json.load(f)

    html_out = render_diff(report_a, args.label_a, report_b, args.label_b)

    with open(args.output, 'w', encoding='utf-8') as f:
        f.write(html_out)

    print(f'Diff report written to: {args.output}')


if __name__ == '__main__':
    main()
