---
name: "Current Sprint Report"
description: "Fetch active sprint Jira issues for a given team (by Team Name custom field), group by status and assignee with days-in-status and blocker flags, compute sprint progress, and post a sprint report to a Teams channel"
when_to_use: "When generating a current sprint status report for any Jira team — run manually as needed or via cron"
allowed-tools: "Bash(node skills/send-message-to-teams/send-teams-message.js:*), Bash(node:*)"
---

# Current Sprint Report

## Purpose

Generate and post a sprint status report for a team's items in the active DE sprint to a Teams channel.

Issues are filtered using the Jira custom field:
- **Field**: `Team Name` (`customfield_10098`)
- **Value**: provided as a parameter (e.g. `DX-Platform-Pune`)

The report:
- Groups items by **status**, then by **assignee** within each status
- Shows **how many days** each item has been in its current status
- Flags **blocked** items
- Shows a **sprint progress summary** (% of team's issues Done or Removed)

## Parameters

| Parameter   | Required | Description                                                     | Example             |
|-------------|----------|-----------------------------------------------------------------|---------------------|
| `team_name` | Yes      | Value of the `Team Name` Jira custom field (`customfield_10098`) | `DX-Platform-Pune`  |
| `webhook_url_env_var` | Yes | Name of the `.env` variable holding the Teams webhook URL | `DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL` |

## Configuration

Add the Teams webhook URL to your `.env` file (copy from `.env.dist`):
```
DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL=<your-webhook-url>
```

## Core Workflow

### Step 1: Fetch Issues from the Active Sprint

Use `mcp__atlassian__jira_search` directly with `sprint in openSprints()` — no board ID needed:

```
mcp__atlassian__jira_search
  jql: 'project = DE AND sprint in openSprints() AND "Team Name" = "<team_name>" AND issuetype in (Bug, Story, Task)'
  fields: ["summary", "status", "assignee", "issuelinks", "customfield_10098", "customfield_10020", "customfield_10038", "created"]
  max_results: 100
```

Replace `<team_name>` with the value of the `team_name` parameter (e.g. `DX-Platform-Pune`).

Only **Bug**, **Story**, and **Task** issue types are included. Sub-tasks, Spikes, QA tasks, and other types are excluded.

The Jira fields used are:
- **Team Name**: `customfield_10098` (clause name: `"Team Name"`) — used for filtering
- **Sprint**: `customfield_10020` — array of sprint objects; find the one with `state == "active"` for the sprint name
- **Story Points**: `customfield_10038` — float value (e.g. `5.0`); treat null as 0

If the response is paginated (`startAt` + `maxResults` < `total`), fetch all pages before proceeding.

Extract per issue:
- `key` (e.g. `DE-12345`)
- `fields.summary`
- `fields.status.name`
- `fields.assignee.displayName` — use `"Unassigned"` if null
- `fields.issuelinks` — look for entries where `type.inward == "is blocked by"` and the linked issue status is not `"Done"`
- `fields.sprint.name` — use the sprint name from any issue (all will share the same active sprint name)

If no issues are returned, stop and report: `"No active sprint issues found for team '<team_name>' in project DE."`

### Step 2: Fetch Changelogs for Days-in-Status

```
mcp__atlassian__jira_batch_get_changelogs
  issue_ids_or_keys: [<all issue keys from Step 1>]
```

For each issue, scan the changelog items **in reverse chronological order** and find the first entry where `field == "status"`. The `created` timestamp of that entry is the last status transition date.

Calculate:
```
days_in_status = floor((now_ms - last_transition_ms) / 86400000)
```

If no status transition is found in the changelog, fall back to the issue's **creation date**:
```
days_in_status = floor((now_ms - issue_created_ms) / 86400000)
```

This means newly created issues that have never had a status transition will show how long they've been sitting since creation. To support this, include `created` in the fields fetched in Step 1.

### Step 3: Compute Sprint Progress

Statuses considered **completed**: `Done`, `Resolved`, `Closed`, `Won't Fix`, `Removed`, `Cancelled`

```
completed_count = issues where status is in completed statuses
total_count     = all issues
progress_pct    = floor((completed_count / total_count) * 100)
```

Build a visual progress bar (10 blocks):
```
filled  = floor(progress_pct / 10)
bar     = "▓".repeat(filled) + "░".repeat(10 - filled)
```

Example: 70% → `▓▓▓▓▓▓▓░░░ 70%`

### Step 3b: Compute Team Summary

Build a per-assignee summary table with 6 columns:

| Column | Description |
|--------|-------------|
| Assignee | `fields.assignee.displayName` |
| Issues | Total issues assigned to this person in the sprint |
| SP Assigned | Sum of `customfield_10038` (story points) across their issues; treat null as 0 |
| Concerning | Count of their non-completed issues with `days_in_status > 5` |
| Completed | Count of their issues with a completed status |
| SP Completed | Sum of story points for their completed issues |

Render this table **above** the status summary lines.

### Step 4: Build the Message

**IMPORTANT — use markdown table syntax (pipe-separated `| col |` rows) for ALL tables below. Never use bullet points for issue lists. The `send-teams-message.js` script converts markdown tables into native Adaptive Card Table elements that render with grid lines in Teams.**

**Status groups:**

| Status name(s)                          | Icon | Label        |
|-----------------------------------------|------|--------------|
| In Progress, In Development             | 🔄   | IN PROGRESS  |
| In Code Review, In Review, Code Review  | 🔍   | IN REVIEW    |
| To Do, Open, Backlog, New               | 📋   | TO DO        |
| Done, Resolved, Closed                  | ✅   | DONE         |
| Removed, Cancelled, Won't Fix           | 🗑️   | REMOVED      |
| (anything else)                         | 📌   | (status name)|

Each status group is rendered as a **single count line only** — no tables. The detailed per-issue breakdown is in Sprint Insights.

**Full message template (copy this structure exactly):**
```
🗓️ **Sprint Report — <team_name> | <Sprint Name>** | <Weekday, DD Mon YYYY>

**Sprint Progress: ▓▓▓░░░░░░░ 30%** — 6 of 20 issues completed

| Assignee | Issues | SP Assigned | Concerning | Completed | SP Completed |
|---|---|---|---|---|---|
| Jane Smith | 3 | 8 | 2 | 1 | 3 |
| John Doe | 2 | 5 | 0 | 0 | 0 |

🔄 **IN PROGRESS**: 12 issues
🔍 **IN REVIEW**: 2 issues
📋 **TO DO**: 4 issues
✅ **DONE**: 2 issues

🔍 **Sprint Insights**

⚠️ **Concerning & Approaching** _(same status >= 5 days)_

| Issue | Assignee | Status | Days |
|---|---|---|---|
| [DE-5678](https://nice-ce-cxone-prod.atlassian.net/browse/DE-5678) 🚧 | Jane Smith | In Progress | 10d |
| [DE-9033](https://nice-ce-cxone-prod.atlassian.net/browse/DE-9033) | John Doe | To Do | 23d |

🏆 **Wins** _(completed within 5 days)_

| Issue | Assignee | Days |
|---|---|---|
| [DE-2222](https://nice-ce-cxone-prod.atlassian.net/browse/DE-2222) | Jane Smith | 3d |

🚧 **Blocked**: ✅ No blockers detected

• <N> in progress | <N> done | <N> total — <pct>% complete


---
_Please reply in this thread with your updates or blockers._
```

**Sprint Insights rules:**

Each insight header must be followed by a **blank line** so Teams renders it as a paragraph break.

**⚠️ Concerning & Approaching table** — always rendered as a markdown table, never as bullet points:
- Columns: `Issue | Assignee | Status | Days` (4 columns only)
- Issue column: `[DE-XXXXX](https://nice-ce-cxone-prod.atlassian.net/browse/DE-XXXXX)` — append ` 🚧` if blocked
- Include all non-completed issues with `days_in_status >= 5`, sorted by assignee name (ascending)
- Issues with `days_in_status == 5` are included in the same table (no separate section)
- If no issues qualify, render the table header row only (no data rows)

**🏆 Wins table** — markdown table with columns `Issue | Assignee | Days`:
- Include completed issues where time from first In Progress → completion ≤ 5 days
- Omit this section entirely if there are no wins

**🚧 Blocked** — always shown; show `✅ No blockers detected` if none

Close with a one-line overall count:
```
• <N> in progress | <N> done | <N> total — <pct>% complete
```

### Step 5: Post to Teams (two messages)

**IMPORTANT**: Teams Adaptive Cards have an undocumented internal limit of ~130 combined table cells across all `Table` elements in one message. The Team Summary (up to ~60 cells) plus the Concerning table (can be 70+ cells) will exceed this limit and trigger an HTTP 413 error. **Always send two separate messages.**

**Message 1 — Overview** (header + progress + team summary + status counts):

Split the full message at the `🔍 **Sprint Insights**` line. Message 1 is everything before it.

```bash
node skills/send-message-to-teams/send-teams-message.js \
  -t "Current Sprint Report" \
  -m "<message-1-overview>" \
  -w "$<webhook_url_env_var>" \
  --color "0078D7"
```

**Message 2 — Sprint Insights** (concerning + wins + blocked + footer):

Message 2 starts at `🔍 **Sprint Insights**` and includes everything through the footer.

```bash
node skills/send-message-to-teams/send-teams-message.js \
  -t "Sprint Insights" \
  -m "<message-2-insights>" \
  -w "$<webhook_url_env_var>" \
  --color "0078D7"
```

Load the webhook URL from `.env` before running. Replace `<webhook_url_env_var>` with the actual env var name (e.g. `DX_CLAUDE_TEAMS_PLATFORM_PUNE_WEBHOOK_URL`).

## Troubleshooting

| Problem | Resolution |
|---------|-----------|
| No issues found | No issues have `Team Name = <team_name>` in the active sprint — verify the field is set on issues and the team name matches exactly |
| Webhook URL missing | Set the webhook URL env var in `.env` |
| Paginated sprint issues | Collect all pages before Step 2 |
| Changelog missing for an issue | Fall back to `created` date to compute days — ensure `created` is fetched in Step 1 |
| HTTP 413 from Teams | Too many Adaptive Card table cells combined — split into two messages as described in Step 5 |
| Teams message too long (>28KB) | Exclude `DONE` items from message body; keep them in the progress line only |
