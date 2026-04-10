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
python3 "${SKILL_DIR}/scripts/merge-reports.py" "${OUTPUT_DIR}" --date YYYY-MM-DD
```

Pass `--date` with the **calendar date of this daily run** (e.g. `2026-04-03` for the April 3rd cycle), not the date of the dominant spike within the data. A 24-hour Kibana window straddles two calendar days; using the run date ensures KB entries are correctly dated and day-by-day recurring/disappeared tracking stays aligned. If omitted, the date is inferred from the earliest `generated` timestamp in the input reports (which is the script execution date, not the data date).

---

## Step 2: Classify and Store

```bash
python3 "${SKILL_DIR}/scripts/classify-and-store.py" \
  --report "${OUTPUT_DIR}/report.json" \
  --time-from "2026-04-07T08:00" \
  --time-to   "2026-04-08T08:00"
```

Optional flags:
- `--time-from 2026-04-07T08:00` — start of the Kibana query window (ISO datetime). Sets the entry ID date and is stored in every KB entry for full provenance.
- `--time-to 2026-04-08T08:00` — end of the Kibana query window. Combined with `--time-from` to compute `window_hours` (clipped to the entry date, see below).
- `--date 2026-04-02` — override the report date shown in the summary header and used for the lookback window. Defaults to today.
- `--lookback-days 7` — how many days back to consider "recent" for NEW vs RECURRING (default: 7)
- `--collection dx_known_errors` — KB collection to use (default: `dx_known_errors`)
- `--dry-run` — preview classification without writing to KB

The script uses `cxone-kb` CLI for all KB operations. Authentication is handled automatically via `gh` CLI.

### Time-range-aware entry IDs and escalation

**Why `--time-from` / `--time-to` matter:**

Without these flags, running the skill twice for different windows on the same date (e.g. "7.4 8:00→8.4 8:00" and then "8.4 8:00→9.4 8:00", both nominally dated 8.4) would cause the second run to overwrite the first entry and falsely classify errors as ESCALATING due to the higher full-day counts.

With `--time-from` / `--time-to`:

1. **Entry ID uses the range-start date** — `{label}-2026-04-07` vs `{label}-2026-04-08`. Different windows → different IDs → no overwrite.
2. **`window_hours` is clipped to the entry date** — a cross-day range like "7.4 8:00→8.4 8:00" stores `window_hours=16.0` for the Apr 7 entry (8:00→midnight), not 24.0. This makes consecutive daily entries with the same local start time directly comparable.
3. **Window-mismatch guard** — if a matched previous entry has a `window_hours` that differs by more than 20 % from the current run, the count comparison is skipped and the error is reported as RECURRING with a `⚠ window Xh vs Yh — counts not comparable` note rather than a potentially misleading ESCALATING.

**Worked example:**

| Run | Kibana range | `--time-from` | Entry ID | `window_hours` stored |
|---|---|---|---|---|
| 1 | 7.4 8:00 → 8.4 8:00 | `2026-04-07T08:00` | `error-2026-04-07` | 16.0 h (clipped to Apr 7) |
| 2 | 8.4 8:00 → 9.4 8:00 | `2026-04-08T08:00` | `error-2026-04-08` | 16.0 h (clipped to Apr 8) |

Run 2 sees Run 1's entry → windows are equal (16 h ≈ 16 h) → normal escalation check applies.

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
