#!/usr/bin/env python3
"""
classify-and-store.py

Reads report.json from a kibana-investigate run, compares each error against
dx_known_errors KB history using the cxone-kb CLI tool, classifies as
NEW/RECURRING/ESCALATING, finds DISAPPEARED errors, stores today's results,
and prints a diff summary.

Usage:
    python3 classify-and-store.py \\
        --report /path/to/report.json \\
        [--collection dx_known_errors] \\
        [--date 2026-04-02] \\
        [--time-from 2026-04-07T08:00] \\
        [--time-to 2026-04-08T08:00] \\
        [--lookback-days 7] \\
        [--dry-run]

Time range flags:
    --time-from / --time-to record the Kibana query window in every KB entry and
    drive the entry ID (using the range-start date), so two runs covering different
    windows on the same calendar day never overwrite each other.  They also gate
    the escalation check: if a matched previous entry was collected over a window
    that differs by more than 20 % from the current one, counts are flagged as
    not comparable instead of triggering a false ESCALATING classification.

Prerequisites:
    - cxone-kb CLI installed and available globally
    - gh CLI authenticated (cxone-kb uses it for JWT token generation)
"""

import argparse
import json
import re
import subprocess
import sys
from datetime import date, datetime, timedelta, timezone

COLLECTION = "dx_known_errors"

# Maps extract_component() values to GitHub repository names
COMPONENT_TO_REPO = {
    "channel-integrations-chat": "BrandEmbassy/channel-integrations",
    "lambda-chat-gateway": "BrandEmbassy/lambda-chat-gateway",
    "livechat-window": "BrandEmbassy/livechat-window",
}

# Meta block pattern embedded in content for structured retrieval.
# Optional fields (data_date, time_from, time_to, window_hours) are backward
# compatible — entries written before these were added still parse correctly.
#
# Groups:
#   1=priority  2=env_count  3=total_count  4=envs  5=date(entry/range-start)
#   6=data_date(spike date, optional)
#   7=time_from  8=time_to  9=window_hours  (all optional, present together)
META_PATTERN = re.compile(
    r'\[meta: priority=([^,]+),env_count=(\d+),total_count=(\d+),envs=(.*?),date=([^,\]]+)'
    r'(?:,data_date=([^,\]]+))?'
    r'(?:,time_from=([^,\]]+),time_to=([^,\]]+),window_hours=([^\]]+))?\]'
)


# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

def parse_args():
    p = argparse.ArgumentParser(
        description="Classify Kibana errors against KB history (via cxone-kb) and store results"
    )
    p.add_argument("--report", required=True, help="Path to report.json from kibana-investigate")
    p.add_argument("--collection", default=COLLECTION,
                   help=f"KB collection to use (default: {COLLECTION})")
    p.add_argument("--date", default=None,
                   help="Date of the data being analysed YYYY-MM-DD in UTC (default: today UTC). "
                        "Used in entry IDs and meta blocks — represents when the errors occurred, "
                        "not when the script runs.")
    p.add_argument("--time-from", default=None,
                   help="Start of Kibana query window, ISO format e.g. 2026-04-07T08:00. "
                        "Sets entry ID date and is stored in meta for provenance.")
    p.add_argument("--time-to", default=None,
                   help="End of Kibana query window, ISO format e.g. 2026-04-08T08:00. "
                        "Stored in meta; used with --time-from to compute window_hours.")
    p.add_argument("--lookback-days", type=int, default=7,
                   help="Days to consider 'recent' for NEW vs RECURRING (default: 7)")
    p.add_argument("--dry-run", action="store_true",
                   help="Skip writing to KB, just print what would happen")
    return p.parse_args()


# ---------------------------------------------------------------------------
# cxone-kb CLI helpers
# ---------------------------------------------------------------------------

def _run_cxone_kb(args, capture=True):
    """
    Run a cxone-kb command.

    Returns:
        Parsed JSON (list or dict) on success.
        []   on success with empty output (collection exists but has no results).
        None on error (non-zero exit, timeout, or invalid JSON) — caller can treat
             as "collection unreachable / does not exist".
    """
    cmd = ["cxone-kb"] + args
    try:
        result = subprocess.run(
            cmd,
            capture_output=capture,
            text=True,
            timeout=60,
        )
        if result.returncode != 0:
            stderr = result.stderr.strip() if result.stderr else ""
            if stderr:
                print(f"[WARN] cxone-kb {' '.join(args[:2])}: {stderr[:300]}", file=sys.stderr)
            return None
        if capture:
            stdout = result.stdout.strip()
            return json.loads(stdout) if stdout else []
        return []
    except subprocess.TimeoutExpired:
        print(f"[WARN] cxone-kb {' '.join(args[:2])}: timed out", file=sys.stderr)
        return None
    except json.JSONDecodeError as e:
        print(f"[WARN] cxone-kb {' '.join(args[:2])}: invalid JSON: {e}", file=sys.stderr)
        return None


def _collection_exists(collection):
    """Return True if the collection exists and is reachable, False otherwise."""
    result = _run_cxone_kb(["list", "-c", collection, "-l", "1", "-j"])
    return result is not None  # None = error/not found; [] or [...] = exists


def kb_search(collection, query, lookback_date_str, n_results=5):
    """Search collection for semantically similar entries, filtered client-side by date."""
    entries = _run_cxone_kb(["list", "-c", collection, "--search", query, "-l", str(n_results), "-j"])
    if entries is None:
        return []
    return [
        e for e in entries
        if _entry_date(e) >= lookback_date_str
    ]


def kb_list_recent(collection, lookback_date_str, limit=100):
    """List all entries in collection and filter client-side by date."""
    entries = _run_cxone_kb(["list", "-c", collection, "-l", str(limit), "-j"])
    if entries is None:
        return []
    return [
        e for e in entries
        if _entry_date(e) >= lookback_date_str
    ]


def kb_put(collection, entry_id, label, content, today_str, repository=None, dry_run=False):
    """Upsert an entry into the collection via cxone-kb, expiring after 30 days."""
    if dry_run:
        print(f"  [DRY RUN] would PUT {entry_id}", file=sys.stderr)
        return
    expires_at = (
        date.fromisoformat(today_str) + timedelta(days=30)
    ).isoformat() + "T00:00:00+00:00"
    cmd = [
        "put",
        "-c", collection,
        "-i", entry_id,
        "-desc", label,
        "-cont", content,
        "-t", "dx_chat",
        "-d", "dx-chat",
        "-cat", "errors",
        "-w", "DX",
        "-e", expires_at,
        "-j",
    ]
    if repository:
        cmd += ["-r", repository]
    _run_cxone_kb(cmd)


def _entry_date(entry):
    """Extract date from entry: prefer meta block in content, fall back to createdAt."""
    content = entry.get("content", "")
    m = META_PATTERN.search(content)
    if m:
        return m.group(5)  # date field from meta block
    created_at = entry.get("createdAt", "")
    return created_at[:10] if created_at else ""


def _parse_meta(entry):
    """Parse the embedded [meta: ...] block from content. Returns dict or None."""
    content = entry.get("content", "")
    m = META_PATTERN.search(content)
    if not m:
        return None
    result = {
        "priority": m.group(1),
        "env_count": int(m.group(2)),
        "total_count": int(m.group(3)),
        "envs": m.group(4),
        "date": m.group(5),
    }
    if m.group(6):  # optional data_date (spike date)
        result["data_date"] = m.group(6)
    if m.group(7):  # optional time-range fields (present together)
        result["time_from"] = m.group(7)
        result["time_to"] = m.group(8)
        try:
            result["window_hours"] = float(m.group(9))
        except (ValueError, TypeError):
            pass
    return result


def _entry_last_seen_date(entry):
    """Return the best 'last seen' date for display in the disappeared list.

    Uses the time_to date (end of the Kibana query window) as the upper bound —
    if an error appears in a report at all, it was observed somewhere within
    [time_from, time_to).  Falls back to the entry date (range-start) for
    entries written before time_to was recorded.
    """
    content = entry.get("content", "")
    m = META_PATTERN.search(content)
    if m:
        time_to = m.group(8)  # time_to e.g. "2026-04-08T08:00"
        if time_to:
            return time_to[:10]
        return m.group(5)  # fall back to entry date (range-start)
    created_at = entry.get("createdAt", "")
    return created_at[:10] if created_at else ""


# ---------------------------------------------------------------------------
# Time range helpers
# ---------------------------------------------------------------------------

def compute_window_hours(time_from_str, time_to_str, entry_date_str=None):
    """
    Compute window duration in hours from ISO datetime strings.

    When entry_date_str is provided the window is clipped to that calendar day
    before computing the duration.  This makes cross-day ranges comparable: e.g.
    both "7.4 08:00 → 8.4 08:00" (entry date 7.4) and "8.4 08:00 → 9.4 08:00"
    (entry date 8.4) clip to 16 h, whereas without clipping the former would
    show 24 h and the comparison would falsely trigger a window mismatch.

    Returns float or None if either arg is missing/unparseable or the clipped
    window has zero (or negative) duration.
    """
    if not time_from_str or not time_to_str:
        return None
    try:
        t_from = datetime.fromisoformat(time_from_str)
        t_to = datetime.fromisoformat(time_to_str)
        if entry_date_str:
            day_start = datetime.fromisoformat(entry_date_str + "T00:00:00")
            day_end = day_start + timedelta(days=1)
            t_from = max(t_from, day_start)
            t_to = min(t_to, day_end)
        seconds = (t_to - t_from).total_seconds()
        return seconds / 3600 if seconds > 0 else None
    except ValueError:
        return None


# ---------------------------------------------------------------------------
# Content builder
# ---------------------------------------------------------------------------

def build_content(label, description, root_cause, recommendation,
                  priority, env_count, total_count, envs, today_str,
                  traces_by_env=None, data_date=None,
                  time_from=None, time_to=None, window_hours=None):
    """
    Build the full content string with embedded meta block for structured retrieval.

    Format:
        {label}: {description}. Root cause: {root_cause}. Recommendation: {recommendation}.
        Example traces: env1: trace1, trace2; env2: trace3
        [meta: priority=...,env_count=...,total_count=...,envs=...,date=...
               [,data_date=...][,time_from=...,time_to=...,window_hours=...]]

    date      = entry/range-start date (used for lookback filtering)
    data_date = actual spike date from kibana-investigate (stored for provenance)
    """
    parts = [f"{label}:"]
    if description:
        parts.append(f" {description.rstrip('.')}")
    if root_cause:
        parts.append(f". Root cause: {root_cause.rstrip('.')}")
    if recommendation:
        parts.append(f". Recommendation: {recommendation.rstrip('.')}")
    text = "".join(parts).rstrip(".") + "."

    # Append example traces per env (if available)
    if traces_by_env:
        trace_parts = []
        for env_name, traces in traces_by_env.items():
            trace_parts.append(f"{env_name}: {', '.join(traces[:3])}")
        if trace_parts:
            text += f"\nExample traces: {'; '.join(trace_parts)}"

    envs_str = ",".join(envs) if isinstance(envs, list) else envs
    meta = (
        f"[meta: priority={priority},env_count={env_count},"
        f"total_count={total_count},envs={envs_str},date={today_str}"
    )
    if data_date:
        meta += f",data_date={data_date}"
    if time_from and time_to and window_hours is not None:
        meta += f",time_from={time_from},time_to={time_to},window_hours={window_hours:.1f}"
    meta += "]"
    return f"{text}\n{meta}"


# ---------------------------------------------------------------------------
# Error data helpers
# ---------------------------------------------------------------------------

def extract_env_name(env_key):
    """'be-eu1-prod / errors-channel-integrations-chat' → 'be-eu1-prod'"""
    return env_key.split(" / ")[0].strip()


def extract_component(env_key):
    """'be-eu1-prod / errors-channel-integrations-chat' → 'channel-integrations-chat'"""
    parts = env_key.split(" / ")
    if len(parts) < 2:
        return "unknown"
    config = parts[1].strip()
    return config[len("errors-"):] if config.startswith("errors-") else config


def join_errors(report):
    """
    Join summary.errors[] with environments[*].errors[] by label.

    Returns a list of unified error dicts:
        label, priority, total_count, env_count, envs (list),
        component (str), description, recommendation, root_cause
    """
    environments = report.get("environments", {})
    summary_errors = report.get("summary", {}).get("errors", [])

    env_data_by_label = {}
    for env_key, env_info in environments.items():
        rc = env_info.get("root_cause", "")
        env_date = env_info.get("data_date", "")  # per-env date from analysis agent
        for err in env_info.get("errors", []):
            label = err.get("label", "")
            if not label:
                continue
            env_data_by_label.setdefault(label, []).append({
                "env_key": env_key,
                "description": err.get("description", ""),
                "recommendation": err.get("recommendation", ""),
                "root_cause": rc,
                "example_traces": err.get("example_traces", []),
                "data_date": err.get("data_date", env_date),
            })

    joined = []
    for summary_err in summary_errors:
        label = summary_err.get("label", "")
        if not label:
            continue

        entries = env_data_by_label.get(label, [])

        description = next((e["description"] for e in entries if e["description"]), "")
        recommendation = next((e["recommendation"] for e in entries if e["recommendation"]), "")
        root_cause = next((e["root_cause"] for e in entries if e["root_cause"]), "")

        env_names = list(dict.fromkeys(
            extract_env_name(e["env_key"]) for e in entries
        ))
        components = list(dict.fromkeys(
            extract_component(e["env_key"]) for e in entries
        ))

        # Collect example trace IDs per environment
        traces_by_env = {}
        for e in entries:
            env_name = extract_env_name(e["env_key"])
            traces = e.get("example_traces", [])
            if traces:
                traces_by_env.setdefault(env_name, []).extend(traces)

        if not env_names:
            env_names = list(dict.fromkeys(
                extract_env_name(k) for k in summary_err.get("envs", [])
            ))
            components = list(dict.fromkeys(
                extract_component(k) for k in summary_err.get("envs", [])
            ))

        # Pick the earliest data_date across environments for this error
        error_dates = [e["data_date"] for e in entries if e.get("data_date")]
        error_date = min(error_dates) if error_dates else ""

        joined.append({
            "label": label,
            "priority": summary_err.get("priority", "Low"),
            "total_count": summary_err.get("total_count", 0),
            "env_count": summary_err.get("env_count", 0),
            "envs": env_names,
            "component": ",".join(components) if components else "unknown",
            "description": description,
            "recommendation": recommendation,
            "root_cause": root_cause,
            "traces_by_env": traces_by_env,
            "data_date": error_date,
        })

    return joined


# ---------------------------------------------------------------------------
# Classification
# ---------------------------------------------------------------------------

def classify_error(err, collection, lookback_date_str, is_first_run=False,
                   current_window_hours=None):
    """
    Classify a single error against KB history via cxone-kb semantic search.

    On the first run (collection did not previously exist) all errors are
    immediately classified as new without querying the KB.

    Matching strategy (without distance scores):
      - Search for semantically similar entries within the lookback window
      - Only treat as recurring if top result's label overlaps with current label
      - If no results or no label overlap → new

    Window-aware escalation guard:
      - If both the current run and the matched KB entry carry window_hours, and
        the two windows differ by more than 20 %, the count comparison is skipped
        (window_mismatch=True) and the error is classified as recurring rather than
        escalating to avoid false positives from comparing different time spans.

    Returns:
        canonical_label  (str)        — existing label if matched, else original
        classification   (str)        — "new" | "recurring" | "escalating"
        prev_meta        (dict|None)  — parsed meta from closest KB entry, if any
        window_mismatch  (bool)       — True when escalation check was skipped due
                                        to incomparable window sizes
    """
    label = err["label"]
    if is_first_run:
        return label, "new", None, False
    # Use label + description only for search query — full content string exceeds the
    # API's ~600-char validation limit and causes 404 errors.
    description = err.get("description", "")
    search_query = f"{label}: {description}"[:500] if description else label[:500]

    results = kb_search(collection, search_query, lookback_date_str, n_results=3)

    if not results:
        return label, "new", None, False

    best = results[0]
    top_label = (best.get("description") or "").lower()
    current_label = label.lower()
    if not top_label or not (
        top_label in current_label or current_label in top_label or top_label == current_label
    ):
        return label, "new", None, False

    canonical_label = best.get("description", label) or label
    prev_meta = _parse_meta(best)

    if prev_meta:
        prev_count = prev_meta["total_count"]
        prev_env_count = prev_meta["env_count"]

        # Window-aware escalation guard
        prev_window = prev_meta.get("window_hours")
        window_mismatch = False
        if current_window_hours is not None and prev_window is not None:
            ratio = abs(current_window_hours - prev_window) / max(prev_window, 1)
            window_mismatch = ratio > 0.2

        if window_mismatch:
            classification = "recurring"
        else:
            is_escalating = (
                err["total_count"] > prev_count or err["env_count"] > prev_env_count
            )
            classification = "escalating" if is_escalating else "recurring"
    else:
        classification = "recurring"
        window_mismatch = False

    return canonical_label, classification, prev_meta, window_mismatch


# ---------------------------------------------------------------------------
# Formatting helpers
# ---------------------------------------------------------------------------

def _format_envs(envs, max_shown=3):
    """Format a list of env names, truncating with '+ N more' if needed."""
    if not envs:
        return "(unknown)"
    shown = envs[:max_shown]
    result = ", ".join(shown)
    if len(envs) > max_shown:
        result += f" +{len(envs) - max_shown} more"
    return result


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    args = parse_args()
    collection = args.collection

    with open(args.report) as f:
        report = json.load(f)

    # Date priority: --date flag > data_date from report > current UTC date
    today_str = (
        args.date
        or report.get("data_date")
        or datetime.now(timezone.utc).strftime("%Y-%m-%d")
    )
    lookback_str = (
        date.fromisoformat(today_str) - timedelta(days=args.lookback_days)
    ).isoformat()

    # Time range: drive entry ID from range-start date when provided
    time_from = args.time_from
    time_to = args.time_to
    entry_date_str = time_from[:10] if time_from else today_str
    # Clip window to the entry date so cross-day ranges (e.g. 7.4 08:00→8.4 08:00)
    # are stored as hours-within-day (16 h) rather than total span (24 h).
    window_hours = compute_window_hours(time_from, time_to, entry_date_str)

    if time_from and time_to:
        duration_str = f"{window_hours:.1f}h" if window_hours is not None else "unknown duration"
        print(
            f"Time range: {time_from} → {time_to} "
            f"({duration_str}). Entry IDs will use date {entry_date_str}.",
            file=sys.stderr,
        )

    summary_errors = report.get("summary", {}).get("errors", [])
    if not summary_errors:
        print(f"=== Chat Error Report {today_str} ===\nNo errors found in report.")
        return

    today_errors = join_errors(report)

    # Detect first run — collection does not exist yet
    is_first_run = not _collection_exists(collection)
    if is_first_run:
        print(
            f"Collection '{collection}' not found — initialising with today's errors "
            f"(all classified as NEW). The collection will be created automatically.",
            file=sys.stderr,
        )
    else:
        print(f"Classifying {len(today_errors)} error(s) against KB history (collection: {collection})...",
              file=sys.stderr)

    new_errors = []
    recurring_errors = []
    escalating_errors = []
    today_labels = set()

    for err in today_errors:
        canonical_label, classification, prev_meta, window_mismatch = classify_error(
            err, collection, lookback_str, is_first_run=is_first_run,
            current_window_hours=window_hours,
        )
        err["canonical_label"] = canonical_label
        err["classification"] = classification
        err["prev_meta"] = prev_meta
        err["window_mismatch"] = window_mismatch
        today_labels.add(canonical_label)

        if classification == "new":
            new_errors.append(err)
        elif classification == "escalating":
            escalating_errors.append(err)
        else:
            recurring_errors.append(err)

    # Find disappeared: recent KB labels not present in today's run (skip on first run)
    failed_envs = set(report.get("failed_environments", []))
    if failed_envs:
        print(f"  Note: {len(failed_envs)} environment(s) failed today — errors seen only in those "
              f"will be marked UNCONFIRMED, not DISAPPEARED.", file=sys.stderr)
    if not is_first_run:
        print("Fetching recent KB entries to detect disappeared errors...", file=sys.stderr)
    recent_entries = [] if is_first_run else kb_list_recent(collection, lookback_str)
    # disappeared_latest: label -> (entry_date for comparison, last_seen for display)
    # entry_date (range-start) is used to pick the most recent entry across lookback window;
    # last_seen (time_to if available, else entry_date) is shown to the user.
    disappeared_latest = {}
    unconfirmed_latest = {}
    for entry in recent_entries:
        entry_label = entry.get("description", "")
        entry_date = _entry_date(entry)
        last_seen = _entry_last_seen_date(entry)
        if entry_label and entry_label not in today_labels:
            if entry_date > disappeared_latest.get(entry_label, ("",))[0] and \
               entry_date > unconfirmed_latest.get(entry_label, ""):
                # If all envs that had this error are in the failed set, we can't confirm disappearance
                if failed_envs:
                    meta = _parse_meta(entry)
                    if meta:
                        entry_envs = {e.strip() for e in meta["envs"].split(",") if e.strip()}
                        if entry_envs and entry_envs.issubset(failed_envs):
                            unconfirmed_latest[entry_label] = entry_date
                            disappeared_latest.pop(entry_label, None)  # prevent dual-list membership
                            continue
                disappeared_latest[entry_label] = (entry_date, last_seen)
    disappeared_errors = [
        {"label": lbl, "last_seen": dates[1]}
        for lbl, dates in disappeared_latest.items()
    ]
    unconfirmed_errors = [
        {"label": lbl, "last_seen": dt} for lbl, dt in unconfirmed_latest.items()
    ]

    # Store today's errors in KB
    if args.dry_run:
        print(f"[DRY RUN] Would store {len(today_errors)} error(s) to '{collection}'.",
              file=sys.stderr)
    else:
        print(f"Storing {len(today_errors)} error(s) to '{collection}'...", file=sys.stderr)

    for err in today_errors:
        label = err["canonical_label"]
        content = build_content(
            label, err["description"], err["root_cause"], err["recommendation"],
            err["priority"], err["env_count"], err["total_count"], err["envs"],
            entry_date_str,
            traces_by_env=err.get("traces_by_env"),
            data_date=err.get("data_date"),
            time_from=time_from, time_to=time_to, window_hours=window_hours,
        )
        # Derive repository from the first component in this error's component list
        first_component = err.get("component", "").split(",")[0].strip()
        repository = COMPONENT_TO_REPO.get(first_component)
        # Entry ID uses range-start date so runs with different windows on the same
        # calendar day produce distinct entries rather than overwriting each other.
        # Expiry is calculated from today (actual storage date).
        kb_put(collection, f"{label}-{entry_date_str}", label, content, today_str,
               repository=repository, dry_run=args.dry_run)

    # --- Print diff summary ---
    print(f"\n=== Chat Error Report {today_str} ===\n")

    print(f"🆕 NEW ({len(new_errors)})")
    for err in new_errors:
        envs_str = _format_envs(err["envs"])
        print(f"  - {err['canonical_label']} [{err['priority']}] — "
              f"{envs_str} ({err['env_count']} env{'s' if err['env_count'] != 1 else ''}, "
              f"{err['total_count']} errors)")

    print()
    all_recurring = recurring_errors + escalating_errors
    print(f"🔁 RECURRING ({len(all_recurring)})")
    for err in all_recurring:
        prev = err.get("prev_meta") or {}
        prev_count = prev.get("total_count", 0)
        prev_env_count = prev.get("env_count", 0)

        if err.get("window_mismatch"):
            prev_window = prev.get("window_hours")
            cur_w = f"{window_hours:.0f}h" if window_hours is not None else "?h"
            prev_w = f"{prev_window:.0f}h" if prev_window is not None else "?h"
            trend_note = f"⚠ window {cur_w} vs {prev_w} — counts not comparable"
            was_str = (
                f"was: {prev_env_count} env{'s' if prev_env_count != 1 else ''}, "
                f"{prev_count} errors; {trend_note}"
            ) if prev else f"first occurrence this cycle; {trend_note}"
            prefix = " "
        else:
            trend = (
                "↑" if err["total_count"] > prev_count
                else ("↓" if err["total_count"] < prev_count else "→")
            )
            was_str = (
                f"was: {prev_env_count} env{'s' if prev_env_count != 1 else ''}, "
                f"{prev_count} errors {trend}"
            ) if prev else "first occurrence this cycle"
            prefix = "↗" if err["classification"] == "escalating" else " "

        print(f"  {prefix} {err['canonical_label']} [{err['priority']}] — "
              f"{err['env_count']} env{'s' if err['env_count'] != 1 else ''}, "
              f"{err['total_count']} errors ({was_str})")

    print()
    print(f"✅ DISAPPEARED ({len(disappeared_errors)})")
    for err in disappeared_errors:
        print(f"  - {err['label']} — last seen {err['last_seen']}")

    if unconfirmed_errors:
        print()
        print(f"⚠️  UNCONFIRMED ({len(unconfirmed_errors)}) — not seen today, but only in environments that failed")
        for err in unconfirmed_errors:
            print(f"  - {err['label']} — last seen {err['last_seen']}")


if __name__ == "__main__":
    main()
