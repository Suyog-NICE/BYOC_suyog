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
        [--lookback-days 7] \\
        [--dry-run]

Prerequisites:
    - cxone-kb CLI installed and available globally
    - gh CLI authenticated (cxone-kb uses it for JWT token generation)
"""

import argparse
import json
import re
import subprocess
import sys
from datetime import date, timedelta

COLLECTION = "dx_known_errors"

# Meta block pattern embedded in content for structured retrieval
META_PATTERN = re.compile(
    r'\[meta: priority=([^,]+),env_count=(\d+),total_count=(\d+),envs=(.*?),date=([^\]]+)\]'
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
    p.add_argument("--date", default=None, help="Report date YYYY-MM-DD (default: today)")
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


def kb_put(collection, entry_id, label, content, today_str, dry_run=False):
    """Upsert an entry into the collection via cxone-kb, expiring after 30 days."""
    if dry_run:
        print(f"  [DRY RUN] would PUT {entry_id}", file=sys.stderr)
        return
    expires_at = (
        date.fromisoformat(today_str) + timedelta(days=30)
    ).isoformat() + "T00:00:00+00:00"
    _run_cxone_kb([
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
    ])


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
    return {
        "priority": m.group(1),
        "env_count": int(m.group(2)),
        "total_count": int(m.group(3)),
        "envs": m.group(4),
        "date": m.group(5),
    }


# ---------------------------------------------------------------------------
# Content builder
# ---------------------------------------------------------------------------

def build_content(label, description, root_cause, recommendation,
                  priority, env_count, total_count, envs, today_str):
    """
    Build the full content string with embedded meta block for structured retrieval.

    Format:
        {label}: {description}. Root cause: {root_cause}. Recommendation: {recommendation}.
        [meta: priority=...,env_count=...,total_count=...,envs=...,date=...]
    """
    parts = [f"{label}:"]
    if description:
        parts.append(f" {description.rstrip('.')}")
    if root_cause:
        parts.append(f". Root cause: {root_cause.rstrip('.')}")
    if recommendation:
        parts.append(f". Recommendation: {recommendation.rstrip('.')}")
    text = "".join(parts).rstrip(".") + "."

    envs_str = ",".join(envs) if isinstance(envs, list) else envs
    meta = (
        f"[meta: priority={priority},env_count={env_count},"
        f"total_count={total_count},envs={envs_str},date={today_str}]"
    )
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
        for err in env_info.get("errors", []):
            label = err.get("label", "")
            if not label:
                continue
            env_data_by_label.setdefault(label, []).append({
                "env_key": env_key,
                "description": err.get("description", ""),
                "recommendation": err.get("recommendation", ""),
                "root_cause": rc,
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

        if not env_names:
            env_names = list(dict.fromkeys(
                extract_env_name(k) for k in summary_err.get("envs", [])
            ))
            components = list(dict.fromkeys(
                extract_component(k) for k in summary_err.get("envs", [])
            ))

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
        })

    return joined


# ---------------------------------------------------------------------------
# Classification
# ---------------------------------------------------------------------------

def classify_error(err, collection, lookback_date_str, is_first_run=False):
    """
    Classify a single error against KB history via cxone-kb semantic search.

    On the first run (collection did not previously exist) all errors are
    immediately classified as new without querying the KB.

    Matching strategy (without distance scores):
      - Search for semantically similar entries within the lookback window
      - Only treat as recurring if top result's label overlaps with current label
      - If no results or no label overlap → new

    Returns:
        canonical_label (str)  — existing label if matched, else original
        classification (str)   — "new" | "recurring" | "escalating"
        prev_meta (dict|None)  — parsed meta from closest KB entry, if any
    """
    label = err["label"]
    if is_first_run:
        return label, "new", None
    # Use label + description only for search query — full content string exceeds the
    # API's ~600-char validation limit and causes 404 errors.
    description = err.get("description", "")
    search_query = f"{label}: {description}"[:500] if description else label[:500]

    results = kb_search(collection, search_query, lookback_date_str, n_results=3)

    if not results:
        return label, "new", None

    best = results[0]
    top_label = (best.get("description") or "").lower()
    current_label = label.lower()
    if not top_label or not (
        top_label in current_label or current_label in top_label or top_label == current_label
    ):
        return label, "new", None

    canonical_label = best.get("description", label) or label
    prev_meta = _parse_meta(best)

    if prev_meta:
        prev_count = prev_meta["total_count"]
        prev_env_count = prev_meta["env_count"]
        is_escalating = (
            err["total_count"] > prev_count or err["env_count"] > prev_env_count
        )
        classification = "escalating" if is_escalating else "recurring"
    else:
        classification = "recurring"

    return canonical_label, classification, prev_meta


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

    today_str = args.date or date.today().isoformat()
    lookback_str = (
        date.fromisoformat(today_str) - timedelta(days=args.lookback_days)
    ).isoformat()

    with open(args.report) as f:
        report = json.load(f)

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
        canonical_label, classification, prev_meta = classify_error(
            err, collection, lookback_str, is_first_run=is_first_run
        )
        err["canonical_label"] = canonical_label
        err["classification"] = classification
        err["prev_meta"] = prev_meta
        today_labels.add(canonical_label)

        if classification == "new":
            new_errors.append(err)
        elif classification == "escalating":
            escalating_errors.append(err)
        else:
            recurring_errors.append(err)

    # Find disappeared: recent KB labels not present in today's run (skip on first run)
    if not is_first_run:
        print("Fetching recent KB entries to detect disappeared errors...", file=sys.stderr)
    recent_entries = [] if is_first_run else kb_list_recent(collection, lookback_str)
    disappeared_latest = {}
    for entry in recent_entries:
        entry_label = entry.get("description", "")
        entry_date = _entry_date(entry)
        if entry_label and entry_label not in today_labels:
            if entry_date > disappeared_latest.get(entry_label, ""):
                disappeared_latest[entry_label] = entry_date
    disappeared_errors = [
        {"label": lbl, "last_seen": dt} for lbl, dt in disappeared_latest.items()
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
            err["priority"], err["env_count"], err["total_count"], err["envs"], today_str
        )
        kb_put(collection, f"{label}-{today_str}", label, content, today_str, dry_run=args.dry_run)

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


if __name__ == "__main__":
    main()
