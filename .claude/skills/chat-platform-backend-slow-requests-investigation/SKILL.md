---
name: "chat-platform-backend-slow-requests-investigation"
description: "Investigate slow platform-backend requests originating from the dfo-chat-integration service across Digital environments using Kibana logs — detects spike periods and identifies probable root causes"
when_to_use: "When investigating slow platform-backend chat requests, detecting performance spikes in lambda-chat-gateway environments, or doing periodic health checks on chat request latency"
allowed-tools: "Bash(bash .claude/skills/chat-platform-backend-slow-requests-investigation/*.sh:*)"
---

# Chat: Platform Backend Slow Requests Investigation

## Purpose

Detect spike periods of slow platform-backend requests originating from the
`dfo-chat-integration` service across one or more environments, sample representative
requests from each spike window, fetch their full log traces, and identify the probable
root cause of the slowness.

**Defaults (always apply unless user overrides):**
| Parameter | Default | Notes |
|-----------|---------|-------|
| Spike interval | 30 minutes | One histogram bucket = 30 min |
| Look-back window | 24 hours | Investigates the last 24 h |
| Slow threshold | 10 000 ms | Requests slower than 10 s |
| Segments per spike | 10 | Spike window divided into 10 equal time segments |
| Samples per segment | 5 | Random requests picked from each segment (→ up to 50 per spike) |

---

## Step 0: Prerequisites

### Authentication

All scripts require `KIBANA_BASIC_AUTH` — a base64-encoded `user:password` string.

Ask the user for Kibana credentials if not already set, then export:

```bash
export KIBANA_BASIC_AUTH="$(echo -n 'user:password' | base64)"
```

### VPN / Tunnel

Internal Kibana URLs (all IC-* and SOV-* envs) require VPN or an SSH tunnel.
If curl fails for an environment, inform the user:
> "Environment X requires a VPN or SSH tunnel. See https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md"

---

## Step 1: Determine Environments to Investigate

Ask the user which environments to investigate, or use **all** if not specified.

Known environments are read dynamically from `developers-manifest` `environments.yml` (all `*-prod` keys).

To see the current list at any time:
```bash
source .claude/skills/chat-platform-backend-slow-requests-investigation/kibana-config.sh
echo "${ALL_ENVS[*]}"
```

If the user provides env names, pass them via `--envs ic-na1-prod,ic-eu1-prod,...` (using the `key` field from environments.yml).

---

## Step 2: Run the Investigation

Run `investigate-all-envs.sh` from the skill directory. It runs the full pipeline
(spike detection → request sampling → log fetching) in parallel for each environment.

```bash
SKILL_DIR=".claude/skills/chat-platform-backend-slow-requests-investigation"
OUTPUT_DIR="/tmp/chat-investigation-$(date +%Y%m%d-%H%M%S)"

# All environments (default)
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/investigate-all-envs.sh" \
  --output-dir "$OUTPUT_DIR"

# Specific environments
KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
  bash "${SKILL_DIR}/investigate-all-envs.sh" \
  --envs ic-na1-prod,ic-eu1-prod \
  --output-dir "$OUTPUT_DIR"
```

**Status values per environment** (written to `<env>.status`):
| Status | Meaning |
|--------|---------|
| `ok_spikes` | Spikes found, log traces written to `<env>/` (one `<request_uuid>.json` per request) |
| `ok_no_spikes` | No slow-request spikes in the time window |
| `no_requests` | Spike detected but no request UUIDs could be sampled |
| `error` | Pipeline failed — check `<env>.log` |

**Output structure** (per environment with `ok_spikes`):

```
<output-dir>/
  <ENV>/
    <request_uuid>.json       ← one file per sampled request; JSON array of log entries sorted by timestamp
    <request_uuid>.json
    ...
  <ENV>.log           ← full pipeline stdout/stderr
  <ENV>.status        ← status string
  <ENV>.summary       ← one-line human summary
```

Each `<uuid>.json` is a JSON array of objects:
```json
[
  { "timestamp": "2026-03-03T13:42:47.591Z", "message": "Request POST ..." },
  { "timestamp": "2026-03-03T13:42:47.614Z", "message": "Running all workflows..." }
]
```

---

## Step 3: Identify Environments with Spikes

After the run, collect the list of environments that produced results:

```bash
ENVS_WITH_SPIKES=()
for f in "${OUTPUT_DIR}"/*.status; do
  env="$(basename "$f" .status)"
  status="$(cat "$f")"
  echo "$env: $status"
  [[ "$status" == "ok_spikes" ]] && ENVS_WITH_SPIKES+=("$env")
done
echo ""
echo "Environments with spikes: ${ENVS_WITH_SPIKES[*]:-none}"
```

If no environments have `ok_spikes`, report "No spikes detected across all environments" and stop.

---

## Step 4: Spawn Per-Environment Analysis Agents (Parallel)

For each environment in `ENVS_WITH_SPIKES`, **spawn one `general-purpose` sub-agent in parallel** using the Agent tool.

All agent invocations must be sent in a **single message** (parallel launch). Do not wait for one to finish before starting the next.

### Agent prompt template

Use this prompt for each sub-agent, substituting `<ENV>`, `<OUTPUT_DIR>`, and `<SKILL_DIR>`:

```
You are a log analysis agent. Analyse the slow-request traces for environment <ENV> and return a structured finding block.

Files:
- Traces:   <OUTPUT_DIR>/<ENV>/   (one <request_uuid>.json per request)
- Patterns: <SKILL_DIR>/root-cause-patterns.md

Steps:
1. Run delta analysis:
   python3 <SKILL_DIR>/analyze-deltas.py <OUTPUT_DIR>/<ENV>

2. Read the spike count and total slow-request count from the output header.

3. Read <SKILL_DIR>/root-cause-patterns.md and match the most common gap pattern
   across sampled requests to a known root cause.

4. Return ONLY the following markdown block (no other prose):

### <ENV>

- **Spike periods**: <N>
- **Slow requests (sampled)**: <M>
- **Root cause**: <description>
- **Confidence**: <High|Medium|Low>
- **Evidence**: <2–4 bullet points from analyze-deltas.py output that support the root cause>
```

### Example Agent tool call (repeat for each env)

```
Agent(
  subagent_type = "general-purpose",
  description   = "Analyse slow requests for <ENV>",
  prompt        = <filled-in template above>
)
```

---

## Step 5: Aggregate Results and Report

Once all per-environment agents have returned their finding blocks, compile and present the final report.

**Show everything.** Report all environments and all spike findings — do not omit environments with only a few spike periods or only a few sampled requests. **Even a single slow request is worth reporting.**

1. Collect every `### <ENV>` finding block returned by the sub-agents.
2. Build a summary covering all investigated environments (spiked, clean, and errored).
3. Present the report to the user.

---

## Troubleshooting

| Problem | Resolution |
|---------|-----------|
| `ERROR: KIBANA_BASIC_AUTH not set` | Export the env var before running (see Step 0) |
| `Empty response / curl failed` | Not on VPN or SSH tunnel for that environment |
| `ERROR: Unknown environment` | Check spelling; env names are case-insensitive |
| `<env>.status = error` | Read `<env>.log` for the full pipeline output |
| `No slow requests found` | Try `--time-range 48` or `--exec-time 5000` to lower the threshold |
| `no_requests` status | Requests in the spike window may all be Guzzle-only (filtered out); try `--exec-time 5000` to widen the filter, or inspect the spike window manually |
| Want more samples per segment | Increase `--count N` |
| Want finer/coarser time coverage | Adjust `--segments N` (more segments = narrower buckets, less segments = wider buckets) |
