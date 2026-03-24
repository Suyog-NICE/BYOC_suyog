---
name: "Detailed Current Sprint Report"
description: "Generate a sprint report for a Jira team. By default produces a clean visual HTML snapshot
  of the active sprint — progress, assignees, blockers, wins, and on-track prediction. Pass
  `detailed=true` to unlock a full progress assessment that adds a delta window (what changed
  in the last N days), PR throughput from GitHub, and velocity vs. ideal rate. Use this skill
  any time someone asks for a sprint report, sprint status, sprint summary, sprint health,
  what the team is working on, or how a sprint is going — with or without the word "detailed"."
when_to_use: "When generating a detailed current sprint status report for any Jira team — run manually as needed or via cron"
allowed-tools: "Bash(node skills/send-message-to-teams/send-teams-message.js:*), Bash(node:*)"
---

# Sprint Report

Generate a sprint status report for a team. Supports two modes controlled by a single parameter:

**Parameters:**
- `team_name` — value of the Team Name Jira custom field (e.g. `DX-Platform-Pune`). Ask if not provided.
- `detailed` — `true` or `false` (default: **false**). When `true`, adds delta analysis and PR throughput sections.
- `days_back` — integer (default: **3**). How many days back the delta window covers. Only used when `detailed=true`. Parse natural language: "since yesterday" → 1, "this week" → 7, "last 3 days" → 3.

---

## Step 1: Fetch Issues + Changelogs (Single API Call)

Use `fetchAtlassian` with changelog expansion so all issue data and history arrive together. Do NOT make individual `getJiraIssue` calls per issue — on large sprints that floods the context window.

```
GET /rest/api/3/search
jql: project = DE AND sprint in openSprints() AND "Team Name" = "<team_name>" AND issuetype in (Bug, Story, Task)
fields: summary,status,assignee,issuelinks,customfield_10098,customfield_10020,customfield_10038,created
expand: changelog
maxResults: 100
```

Paginate with `startAt=100, 200, …` if total > 100. If no issues found, stop and report it.

Extract per issue:
- `key`, `summary`, `status.name`
- `assignee.displayName` (or "Unassigned")
- `issuelinks` — blocked-by entries where the linked issue's status ≠ Done
- `customfield_10038` — story points (null → 0)
- `changelog.histories` — all status transition history
- `created` — issue creation date

Also extract sprint metadata from `customfield_10020[0]`: `name`, `startDate`, `endDate`.
 
---

## Step 2: Compute Days-in-Status

From the inline changelog (no extra calls needed):
1. Filter `changelog.histories` to entries where any item has `field == "status"`
2. Take the most recent entry (sort by `created` desc)
3. `days_in_status = floor((now_ms − Date.parse(entry.created)) / 86400000)`
4. Fall back to issue `created` date if no status transitions exist

---

## Step 3: Compute Core Sprint Metrics

**Completed statuses:** Done, Resolved, Closed, Won't Fix, Removed, Cancelled

```
progress_pct  = floor(completed_issues / total_issues * 100)
bar           = "▓".repeat(floor(pct/10)) + "░".repeat(10 − floor(pct/10))
 
total_sp      = sum of all story points
completed_sp  = sum where status is completed
remaining_sp  = total_sp − completed_sp
 
days_elapsed        = max(1, floor((now − sprint_start) / 86400000))
days_remaining      = max(0, ceil((sprint_end − now) / 86400000))
sprint_total_days   = floor((sprint_end − sprint_start) / 86400000)
 
daily_velocity_issues = completed_issues / days_elapsed
projected_finish      = today + ceil(remaining_issues / daily_velocity_issues)   [∞ if velocity = 0]
 
daily_velocity_sp     = completed_sp / days_elapsed                 [only if total SP > 0]
ideal_daily_rate_sp   = total_sp / sprint_total_days
```

On-track status:
- ✅ **On Track** — projected finish ≤ sprint end
- ⚠️ **At Risk** — 1–3 days over sprint end
- 🔴 **Off Track** — >3 days over sprint end
- ➖ **No Data** — zero completions yet

---

## Step 4 (detailed=true only): Compute Delta & PR Throughput

### 4a — Delta Window

```
delta_since = today − days_back
```

From the changelogs already fetched in Step 1, compute:

- **Completed in window** — issues whose status first became Done (or equivalent) on or after `delta_since`
- **Status transitions** — issues that changed status (any transition) on or after `delta_since`
- **Scope creep** — issues whose `created` date is on or after `delta_since` (added mid-sprint)

Also compute `team_size` = count of unique assignees excluding "Unassigned" (used for PR target).

### 4b — PR Throughput

```
github_search_pull_requests
  query: "org:BrandEmbassy is:pr is:merged merged:>=<sprint_start_date>"
  perPage: 100
```

Paginate if needed. Extract the first `DE-\d+` key from each PR title. Keep only PRs whose key is in the sprint issue list. Then:

```
prs_sprint_total     = count of sprint-linked merged PRs
sprint_days_elapsed  = days_elapsed (from Step 3)
avg_prs_per_day      = prs_sprint_total / sprint_days_elapsed
prs_in_window        = PRs where merged_at >= delta_since
target_prs_per_day   = team_size   (1 PR/person/day is the target)
meeting_target       = avg_prs_per_day >= target_prs_per_day
```
 
---

## Step 5: Generate HTML Report

Determine the output path as follows:
1. Extract `<sprint_number>` from the sprint name (e.g. `CX.26.2.188 (18Mar26)` → `CX.26.2.188`)
2. Format `<dateTime>` as `YYYY-MM-DD_HH-MM-SS` using the current local time
3. Resolve `<dx_claude_root>` as the absolute path to the `dx-claude` repository root (the directory containing `CLAUDE.md`)

Write a self-contained HTML file to:
`<dx_claude_root>/tmp/sprint-reports/<sprint_number>/<dateTime>/<team_name>-sprint-report.html`

Create all intermediate directories as needed (e.g. `mkdir -p`).

Load Chart.js from `https://cdnjs.cloudflare.com/ajax/libs/Chart.js/4.4.1/chart.umd.min.js`.

**Design intent:** Clean, professional, scannable. Dark navy header (`#0f172a`), white cards, color-coded status badges. Target width 1200–1600px.
 
---

### Always-present sections (both modes)

**1. Header**
- Team name, sprint name, generated date
- If `detailed=true`, show a small badge: `🔍 Detailed Mode | Delta: last <days_back> day(s)`

**2. Summary Cards (3, side by side)**
- *Progress* — animated progress bar, "X of Y issues · Z SP"
- *Pace & Prediction* — velocity (issues/day and SP/day if applicable), projected finish, days remaining; card background tinted green/amber/red/grey per on-track status
- *Status Breakdown* — donut chart (Chart.js) with issue counts per status group

**3. Assignee Table**
Columns: Assignee | Issues | SP | Concerning | Completed | SP Done | mini inline progress bar
Sort by Concerning desc. Red badge on Concerning > 0.

**4. Sprint Insights (two columns)**
- *⚠️ Concerning* — non-completed issues with `days_in_status ≥ 5`; rows tinted by severity (≥15d red, ≥8d amber, ≥5d yellow); 🚧 if blocked; link opens Jira in new tab
- *🏆 Wins* — completed issues where time from first In Progress → Done ≤ 5 days

**5. Blocked Issues**
Table of blocked issue / blocker / assignee. ✅ no blockers banner if none.

**6. Footer**
"Generated by Claude · \<timestamp\>"
 
---

### Additional sections when detailed=true

Insert these **between** the Summary Cards and the Assignee Table:

**D1. Delta Summary (last `<days_back>` day(s) — since `<delta_since>`)**

A horizontal row of 3 stat cards:
- ✅ **Completed** — N stories → Done (X SP)
- 🔄 **Transitions** — N stories changed status
- ➕ **Scope Added** — N new stories added mid-sprint (show 0 if none, not hidden)

**D2. PR Throughput**

A card with:
- Sprint total: `<prs_sprint_total>` PRs merged over `<sprint_days_elapsed>` days
- Daily avg: `<avg_prs_per_day:.1f>` PRs/day | Target: `<target_prs_per_day>` PRs/day
- Status badge: 🟢 **MEETING TARGET** or 🔴 **BELOW TARGET**
- Window (`<days_back>d`): `<prs_in_window>` PRs merged

---

### Insights rules (both modes)
- **Concerning:** non-completed, `days_in_status ≥ 5`, sorted by assignee; append 🚧 if blocked
- **Wins:** completed where first In Progress → Done ≤ 5 days
- **Blocked:** always shown; ✅ banner if none

---

After saving the file, share the link:

`📊 Sprint report saved → [Open Report](computer://<dx_claude_root>/tmp/sprint-reports/<sprint_number>/<dateTime>/<team_name>-sprint-report.html)`
