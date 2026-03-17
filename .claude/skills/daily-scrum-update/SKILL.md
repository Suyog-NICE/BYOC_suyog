---
name: "Daily Scrum Update"
description: "Fetch active sprint Jira issues for a given team (by Team Name custom field), group by status and assignee with days-in-status and blocker flags, compute sprint progress, and post a daily standup summary to a Teams channel"
when_to_use: "When generating or scheduling a daily scrum standup report for any Jira team — run manually each weekday morning or via cron"
allowed-tools: "Bash(node skills/send-message-to-teams/send-teams-message.js:*), Bash(node:*)"
---

# Daily Scrum Update

## Purpose

Generate and post a daily standup summary for a team's items in the active DE sprint to a Teams channel.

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
  fields: ["summary", "status", "assignee", "issuelinks", "customfield_10098", "sprint", "created"]
  max_results: 100
```

Replace `<team_name>` with the value of the `team_name` parameter (e.g. `DX-Platform-Pune`).

Only **Bug**, **Story**, and **Task** issue types are included. Sub-tasks, Spikes, QA tasks, and other types are excluded.

The Jira field for filtering is:
- **Field ID**: `customfield_10098`
- **Clause name**: `"Team Name"`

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

### Step 4: Build the Message

**Status ordering and icons:**

| Status name(s)                          | Icon | Label        |
|-----------------------------------------|------|--------------|
| In Progress, In Development             | 🔄   | IN PROGRESS  |
| In Code Review, In Review, Code Review  | 🔍   | IN REVIEW    |
| To Do, Open, Backlog                    | 📋   | TO DO        |
| Done, Resolved, Closed                  | ✅   | DONE         |
| Removed, Cancelled, Won't Fix           | 🗑️   | REMOVED      |
| (anything else)                         | 📌   | (status name)|

The `send-teams-message.js` script converts `[text](url)` patterns into Adaptive Card `RichTextBlock` elements with clickable, bold+accent-coloured `TextRun` links. Use standard markdown link syntax for issue keys — they will render as hyperlinks in Teams.

Format each issue line:
```
- [DE-XXXXX](https://nice-ce-cxone-prod.atlassian.net/browse/DE-XXXXX) <summary> — <N> day(s)  [🚧 BLOCKED]
```

Use **double blank lines** between status sections for visual breathing room.

Full message template:
```
🗓️ **Daily Scrum — <team_name> | <Sprint Name>** | <Weekday, DD Mon YYYY>

📊 **Sprint Progress: ▓▓▓▓▓▓▓░░░ 70%** — 7 of 10 issues completed


━━━ 🔄 IN PROGRESS (3) ━━━

**John Doe**
- [DE-1234](https://nice-ce-cxone-prod.atlassian.net/browse/DE-1234) Fix chat integration bug — 3 days
- [DE-5678](https://nice-ce-cxone-prod.atlassian.net/browse/DE-5678) Add new API endpoint — 1 day 🚧 BLOCKED

**Jane Smith**
- [DE-9012](https://nice-ce-cxone-prod.atlassian.net/browse/DE-9012) Implement feature toggle — 2 days


━━━ ✅ DONE (4) ━━━

_4 issues completed._


🔍 **Sprint Insights**

⚠️ **No movement (5+ days):** **DE-5678** (10d), **DE-1234** (5d)
🚀 **Just picked up:** **DE-9012** (today)
✅ **Recently completed:** **DE-2222** (today)
✅ No blockers detected

• 3 in progress | 4 done | 7 total — 57% complete


---
_Please reply in this thread with your updates or blockers._
```

**Done section collapse option:**

If the message risks exceeding the Teams 28KB limit, collapse the Done section when `completed_count >= 20`:

```
━━━ ✅ DONE (39) ━━━
_39 issues completed._
```

**Sprint Insights section** (always after the last status section, before the footer):

Analyse the changelog data to populate:

| Insight | Logic |
|---------|-------|
| ⚠️ No movement | Non-completed issues in same status >= 5 days, sorted by most days first |
| 🚀 Just picked up | Non-completed issues that transitioned to current status within 2 days AND have at least 1 changelog entry |
| ✅ Recently completed | Issues in a completed status that transitioned within the last 2 days |
| 🚧 Blocked | Issues with an active "is blocked by" link; omit line if none, show "✅ No blockers detected" instead |

Each insight line must be followed by a **blank line** so Teams renders it as a paragraph break rather than collapsing everything into a single block.

Close with a one-line overall count:
```
• <N> in progress | <N> done | <N> total — <pct>% complete
```

### Step 5: Post to Teams

```bash
node skills/send-message-to-teams/send-teams-message.js \
  -t "Daily Scrum Update" \
  -m "<formatted-message>" \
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
| Teams message too long (>28KB) | Exclude `DONE` items from message body; keep them in the progress line only |
