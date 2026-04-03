---
name: "Release Report"
description: "Generate a visual HTML release report for a Jira team. Fetches epics via a single
  JQL (Target Release + Team Name + changelog), stories, bugs (by fix version), and the release
  schedule from the Confluence PMO page. Produces a self-contained HTML snapshot with: pie charts
  for epic and bug status, a Release Overview panel (Release Plan with commitment types, scope at
  IP week, scope added post-IP, and a Planning Health sub-section showing scope creep % and
  commitment deviation %; Release Progress with completion %, bugs, and risk signals), sprint
  progression cards, mid-release replanning table, commitment type deviation table, release scope
  creep table, epic details table (status, days in dev/validation, target sprint, commitment type),
  bug detail tables, and alerts. Release history bar chart shows story points for the last 3
  releases. Versioned snapshots saved under tmp/release-reports/<version>/<YYYY-MM-DD>/. Works for
  current and past releases. Use this skill any time someone asks for a release report, release
  status, release health, how epics are tracking, or release overview."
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
- For **past releases**, the report shows the final state with `days_remaining = 0` and no countdown.
- **Epic discovery** uses a single JQL:
  `project = DE AND issuetype = Epic AND "Target Release[Dropdown]" = "<version>" AND "Team Name[Dropdown]" = "<team>" AND status != Removed`
- **Release schedule** (IP week end date and sprint dates) is fetched from the Confluence PMO page
  (page ID `15103062`) and used for scope creep detection and sprint progression cards.
- **Planning Health** thresholds: 0% = green, 1–20% = orange, >20% = red.
