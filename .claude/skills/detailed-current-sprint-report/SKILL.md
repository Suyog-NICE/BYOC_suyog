---
name: "Detailed Current Sprint Report"
description: "Generate a sprint report for a Jira team. Produces a clean visual HTML snapshot
  of the active sprint — progress, assignees, blockers, wins, and on-track prediction. Pass
  `detailed=true` to unlock delta window analysis and PR throughput. Use this skill
  any time someone asks for a sprint report, sprint status, sprint summary, sprint health,
  what the team is working on, or how a sprint is going."
when_to_use: "When generating a current sprint status report for any Jira team"
allowed-tools: "Bash(node skills/detailed-current-sprint-report/generate.js:*), Bash(node skills/send-message-to-teams/send-teams-message.js:*)"
---

# Sprint Report

All data fetching, metric computation, and HTML rendering is handled by `generate.js`.
Claude's role is to run the script and optionally add an executive summary.

**Parameters:**
- `team_name` — Jira "Team Name" custom field value (e.g. `DX-Platform-Pune`).
- `detailed` — `true` or `false` (default: **false**). Adds delta window and PR throughput sections.
- `days_back` — integer (default: **2**). Delta window size. Only used when `detailed=true`.

---

## Step 1: Ask for parameters

Always ask the user for the following before proceeding, even if you think you know the values:

1. **Team name** — which Jira team to report on?
2. **Delta days** — how many days back for the delta window? (default: 2)

---

## Step 2: Run the generator

```bash
node skills/detailed-current-sprint-report/generate.js \
  --team "<team_name>" \
  [--detailed] \
  [--days-back <days_back>]
```

**Examples:**
```bash
node skills/detailed-current-sprint-report/generate.js --team "DX Platform Pune"

node skills/detailed-current-sprint-report/generate.js --team "DX Platform Pune" --detailed --days-back 3
```

The script outputs the file path and a `computer://` link when done.
Share that link with the user.

---

## Step 3: (Optional) Executive summary

If the user asks for a summary or commentary, write 3–5 bullet points covering:
- Overall sprint health (on-track / at-risk / off-track)
- Top 1–2 risks or blockers worth attention
- Any standout wins or scope creep

Keep it brief — the HTML report has the full detail.
