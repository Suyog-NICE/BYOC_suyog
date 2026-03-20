---
name: "kibana-investigate"
description: "Generic config-driven investigation of anomaly spikes in Kibana logs — detects spikes, directly investigates known trace/request IDs, searches by message pattern, or aggregates attribute distributions (e.g. usage by brand/SDK); fetches related logs and adaptively analyzes root causes"
when_to_use: "When investigating error spikes, performance anomalies, specific trace/request IDs, searching for specific error messages, or analyzing usage distributions (e.g. which brands/SDK versions are most active) in Kibana across Digital environments"
allowed-tools: "Bash(bash .claude/skills/kibana-investigate/scripts/*.sh:*),Bash(python3 .claude/skills/kibana-investigate/scripts/*.py:*)"
---

# Kibana: Investigate

## Purpose

Config-driven investigation of Kibana logs. Four modes:

1. **Spike detection** — find time periods with elevated counts, sample events, fetch full traces
2. **Direct investigation** — investigate known trace/request IDs directly
3. **Message search** — find logs matching a message pattern, then fetch full traces
4. **Attribute aggregation** — count events by attribute value (brand, SDK platform/version, etc.) to answer usage questions like "which brands are most active?" or "what SDK versions are in use?"

All modes use a **YAML config file**. See [CONFIG-REFERENCE.md](CONFIG-REFERENCE.md) for format and how to create new configs.

**Ready-to-use configs** in `investigations/`:
- `slow-chat-requests.yml` — slow platform-backend requests from dfo-chat-integration
- `errors-channel-integrations-chat.yml` — ERROR logs in channel-integrations-chat
- `errors-lambda-chat-gateway.yml` — error logs in lambda-chat-gateway (WebSocket, heartbeats)
- `errors-livechat-window.yml` — error logs in livechat window (dfo-chat)
- `chat-websocket-connections.yml` — Chat usage: WebSocket connection counts by brand / SDK

---

## Step 0: Prerequisites

> **Run all commands from the `dx-claude` root directory** (where `.claude/` lives). All paths below assume that as the working directory.

```bash
SKILL_DIR=".claude/skills/kibana-investigate"

# Authentication — ask user for credentials if not set
export KIBANA_BASIC_AUTH="$(echo -n 'user:password' | base64)"

# Output directory — set to a persistent location or use /tmp
OUTPUT_BASE="/tmp"
OUTPUT_DIR="${OUTPUT_BASE}/investigation-$(date +%Y%m%d-%H%M%S)"

# Config file — set after selecting investigation(s) in Step 0.5
CONFIG_FILE="${SKILL_DIR}/investigations/<config>.yml"
```

VPN/tunnel required for internal Kibana. If curl fails:
> "Environment X requires VPN or SSH tunnel. See https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md"

---

## Step 0.5: Select Investigations

**Do NOT blindly run all configs** — pick only those matching the user's area of interest.

### List available investigations

```bash
for f in "${SKILL_DIR}/investigations/"*.yml; do
  echo "$(basename "$f"):"
  grep -E '^(name|description):' "$f" | sed 's/^/  /'
  echo ""
done
```

### Selection rules

**If the user explicitly names configs or services** — use exactly those.

**If the user describes an area** — match against config descriptions:

| User mentions... | Use config(s) |
|---|---|
| "chat", "chat window", "livechat", "dfo-chat" | `errors-livechat-window`, `errors-channel-integrations-chat`, `errors-lambda-chat-gateway` |
| "channel integration", "channel-integration-chat-settings", "chat backend", "chat integration backend" | `errors-channel-integrations-chat` |
| "lambda", "chat gateway", "websocket", "heartbeat" | `errors-lambda-chat-gateway` |
| "slow requests", "platform-backend" | `slow-chat-requests` |
| "all", "everything", no specific area | all configs |

**When uncertain**, present the available configs and ask.

Before proceeding, briefly state which investigation(s) you selected and why. If running multiple configs, run them in parallel.

---

## Step 1: Choose Investigation Mode and Time Range

### 1.1 Mode selection

| User says... | Mode | Go to |
|---|---|---|
| "Investigate error spikes", "Check for anomalies" | **Spike detection** | Step 2A |
| "Investigate this trace ID: abc-123" | **Direct investigation** | Step 2B |
| "Find logs with Connection refused" | **Message search** | Step 2C |
| "How many connections per brand?", "Show usage by brand/SDK", "Which brands have this message?" | **Attribute aggregation** | Step 2D |

### 1.2 Automatic time range selection

Choose the time range based on the user's intent. **Do not always use the 24h default** — match the window to what the user is asking about.

| User intent | Time range | How to pass |
|---|---|---|
| "right now", "currently", "is it happening now?" | **1–2 hours** | `--time-range 1` or `--time-range 2` |
| "around 14:00 UTC", "between 10:00 and 11:00" | **±1 hour around the time** | `--from-ts 2026-03-19T13:00:00Z --to-ts 2026-03-19T15:00:00Z` |
| "today", "this morning", "last few hours" | **6–12 hours** | `--time-range 6` or `--time-range 12` |
| "last 24 hours" or no specific time mentioned | **24 hours** (default) | omit `--time-range` (uses config default) |
| "last week", "past few days" | **48–168 hours** | `--time-range 48` etc. |

**Rules:**
- When the user says "right now" or "what's happening", use `--time-range 1`. A 24h window buries the current situation in historical noise.
- When the user specifies a specific time or time window, compute `--from-ts` / `--to-ts` with ~1 hour padding on each side.
- When uncertain, prefer a shorter window — the user can always ask to widen it.
- Briefly state the time range you chose and why, so the user can adjust if needed.

---

## Step 2A: Spike Detection Mode

Ask the user which environments to investigate, or use **all prod** if not specified.

### Single config

```bash
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/investigate-all-envs.sh" \
  --config "$CONFIG_FILE" \
  --output-dir "$OUTPUT_DIR"

# Or for specific environments:
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/investigate-all-envs.sh" \
  --config "$CONFIG_FILE" \
  --envs ic-na1-prod,ic-eu1-prod \
  --output-dir "$OUTPUT_DIR"
```

### Multiple configs (one merged report)

Run each config into its own named subdir, then collect all results into **one** report. Each config run is a "component" and they all merge into a single `report.json` / `report.html`.

```bash
# Run all configs in parallel — each to a named subdir
for cfg in errors-channel-integrations-chat errors-lambda-chat-gateway errors-livechat-window; do
  KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
    bash "${SKILL_DIR}/scripts/investigate-all-envs.sh" \
    --config "${SKILL_DIR}/investigations/${cfg}.yml" \
    --output-dir "${OUTPUT_DIR}/${cfg}" &
done
wait
echo "All configs done."
```

**Output structure (multi-config):**
```
<output-dir>/
  errors-channel-integrations-chat/
    <ENV>/<correlation_value>.json   <- log traces per sampled event
    <ENV>.log / .status / .summary
  errors-lambda-chat-gateway/
    <ENV>/<correlation_value>.json
    ...
  errors-livechat-window/
    ...
  report-source.txt   <- all agent outputs (created in Step 4)
  report.json         <- merged report (created in Step 4)
  report.html         <- final HTML (created in Step 4)
```

**Output structure (single config):**
```
<output-dir>/
  config.yml                       <- config copy for reproducibility
  <ENV>/<correlation_value>.json   <- one file per sampled event
  <ENV>.log / .status / .summary   <- pipeline logs and status
```

Status: `ok_spikes` | `ok_no_spikes` | `no_samples` | `error`

After running, identify environments with spikes:

```bash
for f in "${OUTPUT_DIR}"/*.status; do
  env="$(basename "$f" .status)"
  echo "$env: $(cat "$f")"
done
```

If none have `ok_spikes`, report "No spikes detected" and stop. Otherwise proceed to Step 3.

---

## Step 2B: Direct Investigation Mode

```bash
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/direct-investigate.sh" ic-na1-prod \
  --config "$CONFIG_FILE" \
  --values "trace-id-1,trace-id-2" \
  --output-dir "$OUTPUT_DIR" -v
```

Proceed to Step 3.

---

## Step 2C: Message Search Mode

```bash
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/message-investigate.sh" ic-na1-prod \
  --config "$CONFIG_FILE" \
  --message "Connection refused" \
  --output-dir "$OUTPUT_DIR" -v
```

Options: `--match-type phrase|match`, `--time-range N` (hours), `--max-matches N`

Proceed to Step 3.

---

## Step 2D: Attribute Aggregation Mode

Runs ES `terms` aggregations to count events by attribute value (e.g. brand, SDK platform, SDK version).
No log sampling or related-log fetching — the output is aggregated counts.
**Skip Steps 3 and 4** — Mode 2D has its own report generation pipeline (see "2D Report Generation" below).

```bash
# Single environment
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/aggregate-attributes.sh" ic-na1-prod \
  --config "$CONFIG_FILE" \
  --time-range 24

# With week-over-week comparison (same window 7 days prior)
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/scripts/aggregate-attributes.sh" ic-na1-prod \
  --config "$CONFIG_FILE" \
  --time-range 24 \
  --compare
```

Options:
- `--time-range N` — look back N hours (default: from config or 24)
- `--top N` — top N values per attribute (default: from config or 15)
- `--compare` — also query the equivalent window 7 days prior and show change %
- `--output-dir DIR` — write `aggregations.json` to DIR for later reference

**Multiple environments**: run in parallel with `--output-dir` to collect JSON for report generation:

```bash
PROD_ENVS=(ic-na1-prod ic-eu1-prod ic-au1-prod ic-uk1-prod ic-ca1-prod
           ic-jp1-prod ic-ae1-prod ic-jo1-prod ic-kr1-prod ic-za1-prod
           ic-na3-prod ic-compliance-prod
           be-eu1-prod be-vfes-prod
           sov-au2-prod sov-eu2-prod sov-eu3-prod sov-uk2-prod sov-uk3-prod)

for env in "${PROD_ENVS[@]}"; do
  KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
    bash "${SKILL_DIR}/scripts/aggregate-attributes.sh" "$env" \
    --config "$CONFIG_FILE" \
    --output-dir "${OUTPUT_DIR}/${env}" &
done
wait
```

### 2D Report Generation

After collecting per-env results, generate a consolidated HTML report:

```bash
# 1. Merge per-env aggregations.json files into one report JSON
python3 "${SKILL_DIR}/scripts/aggregation-to-json.py" \
  --input-dir "$OUTPUT_DIR" \
  --title "Attribute Aggregation: <investigation name>" \
  --output "${OUTPUT_DIR}/aggregation-report.json"

# 2. Render HTML report (uses same CSS/template as json-to-html.py)
python3 "${SKILL_DIR}/scripts/aggregation-to-html.py" \
  --input "${OUTPUT_DIR}/aggregation-report.json" \
  --output "${OUTPUT_DIR}/report.html"

echo "Report saved to: ${OUTPUT_DIR}/report.html"
```

The HTML report includes:
- **Stat cards** — total events, active environments, attributes tracked
- **Global attribute tables** — sortable columns with value, count, % of total
- **Bar charts** — CSS-only horizontal bars for attributes with ≤15 unique values
- **Cross-environment matrices** — values × environments for attributes with ≤30 unique values
- **Per-environment collapsible cards** — sorted by event count descending

When `--compare` is used, all tables also show Previous and Change % columns.

Present the HTML path to the user. Then call out notable patterns
(dominant brands, SDK versions with no traffic, significant week-over-week changes).

---

## Step 3: Adaptive Analysis

> **Note**: Step 3 applies only to modes 2A, 2B, 2C. Mode 2D skips Steps 3 and 4 — present results directly to the user.

For each **(OUTPUT_DIR, ENV) pair** with `ok_spikes` status, **spawn one `general-purpose` sub-agent in parallel**.

Read the agent prompt template from [ANALYSIS-AGENT-PROMPT.md](ANALYSIS-AGENT-PROMPT.md), substituting `<ENV>`, `<OUTPUT_DIR>` (the specific config subdir, e.g. `$OUTPUT_DIR/errors-channel-integrations-chat`), and `<SKILL_DIR>`.

**All agent invocations — across all configs — must be in a single message** (parallel launch). All their outputs feed into **one** `report-source.txt` → **one** `report.json` → **one** `report.html`.

---

## Step 4: Aggregate Results and Report

Once all agents return:

### 4.1 Collect agent outputs

Each analysis agent returns a single ` ```json ` block. Use the Write tool to write all of them into one source file — one block after another, preserving the ` ```json ` fences (the parser uses them to locate each entry):

```
<OUTPUT_DIR>/report-source.txt:

```json
{ "env": "ic-na1-prod", ... }
```

```json
{ "env": "ic-eu1-prod", ... }
```
```

### 4.2 Build report.json

`report-to-json.py` extracts all per-env JSON blocks and computes a cross-environment summary (aggregating error labels across envs, sorted by spread):

```bash
python3 "${SKILL_DIR}/scripts/report-to-json.py" \
  --input "${OUTPUT_DIR}/report-source.txt" \
  --output "${OUTPUT_DIR}/report.json"
```

### 4.3 Render HTML and present

```bash
python3 "${SKILL_DIR}/scripts/json-to-html.py" \
  --input "${OUTPUT_DIR}/report.json" \
  --title "Kibana Investigation: <investigation name>" \
  --output "${OUTPUT_DIR}/report.html"

echo "Report saved to: ${OUTPUT_DIR}/report.html"
```

Present the HTML path to the user. The output directory is **not cleaned up** — results persist for review.

---

## Step 5 — Diff Two Investigation Runs *(optional, only when instructed)*

Run this only when the user explicitly asks to compare two investigation runs.

```bash
python3 "${SKILL_DIR}/scripts/diff-reports.py" \
  --report-a /tmp/investigation-20260317-090000/report.json \
  --label-a "24h — 2026-03-17 09:00 UTC" \
  --report-b /tmp/investigation-20260318-090000/report.json \
  --label-b "24h — 2026-03-18 09:00 UTC" \
  --output /tmp/diff.html
```

| Diff category | Meaning |
|---|---|
| New envs | No spikes in A → spikes in B |
| Resolved envs | Spikes in A → clean in B |
| New error types | Label present in B's env but not A's |
| Resolved errors | Label in A but not B |
| Continuing | Same label in both (shows spread change ↑/↓) |

### JSON schema reference

```json
{
  "generated": "2026-03-18T09:24:00Z",
  "title": "Kibana Investigation: errors-channel-integrations-chat",
  "time_range": { "from": "...", "to": "..." },
  "summary": {
    "envs_with_spikes": 7, "envs_clean": 5, "envs_error": 2,
    "errors": [
      { "label": "valkey-connection-refused", "priority": "High",
        "total_count": 120, "env_count": 3, "envs": ["ic-na1-prod", "..."] }
    ]
  },
  "environments": {
    "ic-na1-prod": {
      "status": "spikes", "spike_count": 3, "total_errors": 45, "duration": "1h 30m",
      "component": "errors-channel-integrations-chat", "confidence": "High",
      "root_cause": "...", "evidence": ["..."],
      "notes": "<optional free-text: cross-error cascades, attribute correlations, caveats>",
      "errors": [{ "label": "...", "priority": "High", "count": 23,
                   "description": "...", "recommendation": "...",
                   "example_traces": ["abc-123"] }],
      "attributes": { "brand_id": {"12345": 40} }
    },
    "ic-eu1-prod": { "status": "no_spikes" }
  }
}
```

---

## Troubleshooting

| Problem | Resolution |
|---------|-----------|
| `KIBANA_BASIC_AUTH not set` | Export the env var (see Step 0) |
| `--config is required` | Pass `--config <path>` to the script |
| `Empty response / curl failed` | Not on VPN or SSH tunnel for that environment |
| `Unknown environment` | Check spelling; use `source scripts/kibana-config.sh && echo "${ALL_ENVS[*]}"` |
| `No spikes found` | Try `--time-range 48` or adjust spike query thresholds |
| `no_samples` status | Events exist but correlation values couldn't be extracted; check correlation_field |
| `No module named 'yaml'` | Install: `pip3 install pyyaml` |
