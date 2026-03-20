#!/usr/bin/env python3
"""Shared CSS and HTML template for Kibana investigation reports.

Imported by json-to-html.py and aggregation-to-html.py to avoid duplication.
"""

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
  /* Sortable table headers */
  th.sortable { cursor: pointer; user-select: none; white-space: nowrap; }
  th.sortable:hover { color: var(--accent); }
  th.sortable::after { content: ' ⇅'; font-size: 0.7em; opacity: 0.35; }
  th.sortable[data-sort="asc"]::after { content: ' ▲'; opacity: 1; color: var(--accent); }
  th.sortable[data-sort="desc"]::after { content: ' ▼'; opacity: 1; color: var(--accent); }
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
<script>
var _priorityRank = {{'high':0,'medium':1,'low':2}};
function _priOrd(s) {{ return _priorityRank[s.toLowerCase()] !== undefined ? _priorityRank[s.toLowerCase()] : 99; }}
function sortTable(th) {{
  var table = th.closest('table');
  var tbodies = Array.from(table.querySelectorAll('tbody'));
  var rows = [];
  tbodies.forEach(function(tb) {{ rows = rows.concat(Array.from(tb.querySelectorAll('tr'))); }});
  var col = Array.from(th.parentNode.children).indexOf(th);
  var asc = th.dataset.sort !== 'asc';
  th.closest('thead').querySelectorAll('th').forEach(function(h) {{ delete h.dataset.sort; }});
  th.dataset.sort = asc ? 'asc' : 'desc';
  var stype = th.dataset.type || 'text';
  rows.sort(function(a, b) {{
    var av = (a.cells[col] ? a.cells[col].textContent : '').trim();
    var bv = (b.cells[col] ? b.cells[col].textContent : '').trim();
    if (stype === 'numeric') {{ return asc ? (parseFloat(av)||0) - (parseFloat(bv)||0) : (parseFloat(bv)||0) - (parseFloat(av)||0); }}
    if (stype === 'priority') {{ return asc ? _priOrd(av) - _priOrd(bv) : _priOrd(bv) - _priOrd(av); }}
    return asc ? av.localeCompare(bv) : bv.localeCompare(av);
  }});
  /* When sorting, merge all rows into the first tbody and reveal hidden ones */
  var mainTbody = tbodies[0];
  rows.forEach(function(r) {{ mainTbody.appendChild(r); }});
  /* Remove now-empty extra tbodies and show-toggle buttons */
  for (var i = 1; i < tbodies.length; i++) {{
    if (tbodies[i].children.length === 0) {{
      var toggle = tbodies[i].nextElementSibling;
      if (toggle && toggle.classList.contains('show-toggle')) toggle.remove();
      tbodies[i].remove();
    }}
  }}
}}
</script>
</head>
<body>
<h1>{title}</h1>
<div class="meta">{meta}</div>
{body}
</body>
</html>
"""
