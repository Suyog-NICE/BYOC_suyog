---
name: chat-errors-analyse
description: "Daily chat error cycle: runs kibana-investigate across all chat configs, classifies errors as NEW/RECURRING/ESCALATING by comparing against KB history, stores today's errors, outputs a diff summary of what changed"
when_to_use: "When running the daily chat error analysis with knowledge-base-backed history tracking (new/recurring/disappeared classification)"
---

# Chat Errors: Analyse

## Purpose

Orchestrates the full daily error cycle for chat services:
1. Fetch today's errors from Kibana using the `kibana-investigate` skill
2. Compare against `dx_known_errors` KB history to classify each error
3. Store today's errors in the KB
4. Output a diff summary: 🆕 NEW / 🔁 RECURRING / ✅ DISAPPEARED

---

## Prerequisites

- **`cxone-kb`** CLI installed and available globally (source: `tools/cxone-kb`):
  ```bash
  cd tools/cxone-kb
  npm install && npm run build && npm link
  ```
- **`gh` CLI** authenticated (`gh auth login`) — `cxone-kb` uses it for JWT token generation
- **Kibana credentials** in env:
  ```bash
  export KIBANA_BASIC_AUTH="$(echo -n 'user:password' | base64)"
  ```

---

## Step 0: Setup

> **Run all commands from the `dx-claude` root directory.**

```bash
SKILL_DIR=".claude/skills/chat-errors-analyse"
OUTPUT_DIR="/tmp/chat-errors-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUTPUT_DIR"
```

---

## Step 1: Fetch Errors from Kibana

Use the `kibana-investigate` skill to run all three chat error configs into `$OUTPUT_DIR`:

- `errors-channel-integrations-chat`
- `errors-lambda-chat-gateway`
- `errors-livechat-window`

Follow kibana-investigate steps 1–4 (spike detection → analysis → report.json). Run configs in parallel, each into its own named subdir (e.g. `${OUTPUT_DIR}/errors-channel-integrations-chat/report.json`).

If no spikes are found across all configs, report "No spikes detected" to the user and stop.

---

## Step 1b: Merge Reports

Merge all three per-config `report.json` files into a single file for the classifier:

```bash
python3 "${SKILL_DIR}/scripts/merge-reports.py" "${OUTPUT_DIR}"
```

---

## Step 2: Classify and Store

```bash
python3 "${SKILL_DIR}/scripts/classify-and-store.py" \
  --report "${OUTPUT_DIR}/report.json"
```

Optional flags:
- `--date 2026-04-02` — override today's date
- `--lookback-days 7` — how many days back to consider "recent" (default: 7)
- `--collection dx_known_errors` — KB collection to use (default: `dx_known_errors`)
- `--dry-run` — preview classification without writing to KB

The script uses `cxone-kb` CLI for all KB operations. Authentication is handled automatically via `gh` CLI.

---

## Step 3: Present Results

Print the diff summary to the user:

```
=== Chat Error Report 2026-04-02 ===

🆕 NEW (2)
  - websocket-auth-timeout [High] — ic-na1-prod, ic-eu1-prod (2 envs, 42 errors)
  - attachment-upload-rejected [Low] — be-eu1-prod (1 env, 8 errors)

🔁 RECURRING (3)
  ↗ custom-fields-put-400 [High] — 3 envs, 415 errors (was: 2 envs, 280 errors ↑)
    app-initialization-failed [High] — 8 envs, 135 errors (was: 8 envs, 120 errors →)

✅ DISAPPEARED (1)
  - invalid-invitation-code-404 — last seen 2026-04-01
```
