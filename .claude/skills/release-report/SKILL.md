---
name: "Release Report"
description: "Generate a visual HTML release report for a Jira team. Shows epic-level Gantt timeline,
  overdue alerts, pie chart of epic status distribution, release history bar chart, predictions
  for open epics, and completion summary. Uses 4-pattern epic discovery (Target Release on epic,
  Target Release on parent capability, empty Target Release filtered by capability name, team
  capability window) to find all relevant epics across all Jira hierarchy patterns. Versioned
  snapshots saved under tmp/release-reports/<version>/<YYYY-MM-DD>/. Works for current and past
  releases. Use this skill any time someone asks for a release report, release status, release
  health, how epics are tracking, or release overview."
when_to_use: "When generating a release report for any Jira team and release version"
allowed-tools: "Bash(node skills/release-report/generate.js:*)"
---

# Release Report

All data fetching, metric computation, and HTML rendering is handled by `generate.js`.
Claude's role is to run the script and optionally add a brief executive summary.

**Parameters:**
- `team_name` — Jira "Team Name" custom field value (e.g. `DX-Platform-Pune`).
- `version` — Jira fixVersion name (e.g. `26.2`, `26.1`, `26.3`). Must match exactly as it appears in Jira.
- `overdue_days` — integer threshold for flagging long-running epics (default: **43**).

---

## Step 1: Collect and resolve parameters

Extract the following from the user's message (ask only if missing):

1. **Team name** — which Jira team to report on?
2. **Release version** — which release? (e.g. `26.2`)
3. **Overdue threshold** — days before an epic is flagged (default: 43, usually leave as-is)

### Resolve team name

The user may provide a natural-language or partial team name (e.g. `"Platform Pune"`, `"Channels"`).
Before running the script, resolve it to the exact Jira `Team Name` field value by running this JQL query:

```
project = DE AND issuetype = Epic AND "Team Name" is not EMPTY
```

Collect all unique `Team Name` values from the results, then match the user's input using:
1. **Exact match** — use as-is if it already matches
2. **Normalized match** — strip spaces/hyphens/underscores and compare case-insensitively (e.g. `"DX Platform Pune"` → `"DX-Platform-Pune"`)
3. **Word-subset match** — all words in the user's input appear in the candidate (e.g. `"Platform Pune"` matches `"DX-Platform-Pune"`)

If exactly one candidate matches → use it.
If multiple candidates match → ask the user to clarify.
If no candidates match → show the full list of known teams and ask the user to pick one.

**Never run the script with an unresolved or guessed team name.**

---

## Step 2: Run the generator

```bash
node skills/release-report/generate.js \
  --team "<team_name>" \
  --version "<version>" \
  [--overdue-days <n>]
```

**Examples:**
```bash
node skills/release-report/generate.js --team "DX Platform Pune" --version "26.2"
```

The script outputs the file path and a `computer://` link when done. Share that link with the user.

---

## Step 3: (Optional) Executive summary

If the user asks for a summary or commentary, write 3–5 bullet points covering:
- Overall release health (on track / at risk / blocked)
- Top 1–2 epics with completion risk
- Any epics that are not started with days remaining
- Any status hygiene issues (epic not updated despite story activity)

Keep it brief — the HTML report has full detail.

---

## Notes

- The report is versioned by date: each run creates a snapshot under
  `tmp/release-reports/<version>/<YYYY-MM-DD>/`
- For **past releases**, the report shows the final state with `days_remaining = 0`
  and no countdown. The Gantt is a historical record.
- Epic discovery uses 4 JQL patterns to find all relevant epics:
  - **Pattern A**: Epic has `"Target Release" = <version>` and `Team = <team>`
  - **Pattern B**: Parent Capability has `"Target Release" = <version>` → child Epics with `Team = <team>` (epics explicitly tagged to a different version are excluded)
  - **Pattern C**: Team epics with `"Target Release" is EMPTY`, filtered client-side by parent capability name containing the version string — handles NFR capabilities that omit the Target Release field
  - **Pattern D**: Team capabilities → child Epics filtered by In Progress date within release window ± 60 days — catches any remaining epics not found by A/B/C
