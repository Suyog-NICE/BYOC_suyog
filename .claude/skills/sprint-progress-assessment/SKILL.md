---
name: "Sprint Progress Assessment"
description: "Assess current sprint progress for a team — delta since N days, velocity, throughput, PR merge rate, and projected completion — with console summary and saved markdown report"
when_to_use: "When you want to assess how the sprint is going, what changed recently, whether the team is on track, and if PR throughput targets are being met"
allowed-tools: "mcp__atlassian__jira_search, mcp__atlassian__jira_batch_get_changelogs, mcp__github__search_pull_requests, Write, Bash"
---

# Sprint Progress Assessment

## Purpose

Produce a comprehensive sprint progress report for a given team, covering:
- **Delta**: what changed in the last N days (status transitions, completed stories, new scope)
- **Velocity & projection**: are we on track to finish the sprint?
- **PR throughput**: is the team merging at the 1 PR/person/day target?
- **Burndown**: ideal pace vs actual pace

Outputs a **console summary** and saves a **markdown report** to `sprint-reports/<sprint-number>-day<sprint-day>/report.md`.

## Parameters

| Parameter   | Required | Default | Description |
|-------------|----------|---------|-------------|
| `team_name` | Yes      | —       | Value of the `Team Name` Jira field (`customfield_10098`), e.g. `DX-Platform-Pune` |
| `days_back` | No       | 1       | How many days back for the delta window. Parsed from natural language |

If `team_name` is not provided, ask for it before proceeding.

Parse `days_back` from the user's prompt:
- "since 3 days" / "last 3 days" / "past 3 days" → 3
- "since yesterday" / "last day" → 1
- "this week" / "last 7 days" → 7
- Not mentioned → default: 1

## Monitored Repositories

Search for merged PRs across the **entire BrandEmbassy GitHub organization** using a single org-scoped query. Do not limit to specific repos.

## Core Workflow

### Step 1: Fetch Active Sprint and Issues

```
mcp__atlassian__jira_search
  jql: 'project = DE AND sprint in openSprints() AND "Team Name" = "<team_name>" AND issuetype in (Bug, Story, Task)'
  fields: ["summary", "status", "assignee", "customfield_10038", "customfield_10098", "sprint", "created"]
  max_results: 100
```

Paginate if needed. If no issues found, stop: `"No active sprint issues found for team '<team_name>'"`

Extract per issue: `key`, `summary`, `status.name`, `assignee.displayName` (or "Unassigned"), `customfield_10038` (story points, default 0 if null).

Extract sprint metadata from any issue's `sprint` field:
- `sprint.name` (e.g. "Platform Sprint 47"), `sprint.startDate`, `sprint.endDate`

**Compute sprint metadata:**
```
today              = current date (date only)
sprint_start       = date portion of sprint.startDate
sprint_end         = date portion of sprint.endDate
sprint_total_days  = (sprint_end - sprint_start).days
sprint_day         = (today - sprint_start).days + 1
days_remaining     = (sprint_end - today).days
delta_since        = today - days_back  (start of delta window)
```

Extract sprint number from sprint name (e.g. "Platform Sprint 47" → `47`). If no number, sanitize sprint name (spaces → hyphens).

**Team size** = count of unique assignees excluding "Unassigned".

### Step 2: Fetch Changelogs

```
mcp__atlassian__jira_batch_get_changelogs
  issue_ids_or_keys: [all issue keys from Step 1]
```

For each issue, extract all changelog items where `field == "status"`, sorted ascending by `created`.

Compute per issue:
- `last_transition_at`: most recent status change timestamp (fallback to issue `created`)
- `completed_at`: timestamp when status first changed TO "Done" (null if not done yet)
- `days_in_status`: `floor((now_ms - last_transition_at_ms) / 86400000)`

For the **delta window** (changes since `delta_since`), identify:
- Issues that transitioned TO "Done" in the window
- Issues that changed status (any transition) in the window
- Issues whose `created` date falls within the window → scope creep flag

### Step 3: Compute Sprint Metrics

**Story point totals:**
```
total_sp       = sum of customfield_10038 for all issues
completed_sp   = sum of customfield_10038 where status == "Done"
in_progress_sp = sum where status in ["In Progress", "In Development", "In Code Review", "In Review"]
remaining_sp   = total_sp - completed_sp
pct_done       = floor((completed_sp / total_sp) * 100) if total_sp > 0 else 0
```

**Velocity:**
```
days_elapsed         = max(sprint_day - 1, 1)
daily_velocity       = completed_sp / days_elapsed
ideal_daily_rate     = total_sp / sprint_total_days
weekly_sp            = sum of customfield_10038 for issues completed (Done) this calendar week (Mon–today)
weekly_stories       = count of issues moved to Done this calendar week
```

**Projection:**
```
if daily_velocity == 0:
  projection = "CRITICAL — no story points completed yet"
else:
  days_to_finish = remaining_sp / daily_velocity
  if days_to_finish <= days_remaining:       projection = "ON TRACK"
  elif days_to_finish <= days_remaining * 1.3: projection = "AT RISK"
  else:                                        projection = "CRITICAL"
```

**Daily burndown table:**
For each sprint day 1..sprint_day, sum `customfield_10038` of issues whose `completed_at` falls on that day.
Build cumulative actual SP completed vs ideal SP (ideal = `ideal_daily_rate * day`).

### Step 4: Fetch Merged PRs

Search the entire BrandEmbassy org for PRs merged since sprint start in a single query:

```
mcp__github__search_pull_requests
  query: "org:BrandEmbassy is:pr is:merged merged:>=<sprint_start_date>"
  perPage: 100
```

Paginate if `total_count` exceeds the page size.

From all results, extract the first `DE-\d+` JIRA key from each PR title.
**Keep only PRs whose extracted JIRA key is in the current sprint's issue key list** (from Step 1).
This ensures PR throughput reflects only work tied to this sprint's issues.

Extract per PR: `number`, `title`, `repository_url` (repo name), `merged_at`, `user.login`, JIRA key.

**PR metrics:**
```
total_prs_sprint       = count of all sprint-linked PRs
sprint_days_elapsed    = max(sprint_day - 1, 1)
team_pr_target         = team_size * sprint_days_elapsed
team_avg_prs_per_day   = total_prs_sprint / sprint_days_elapsed

prs_in_window          = PRs where merged_at >= delta_since
prs_per_day_window     = prs_in_window / days_back

is_meeting_target      = team_avg_prs_per_day >= team_size
```

Group PRs in the delta window by `user.login` for the report.

### Step 5: Console Summary

```
============================================================
  Sprint Progress: <sprint_name> | Day <sprint_day> of <sprint_total_days>
  Team: <team_name> | <days_remaining> days remaining
============================================================

SPRINT HEALTH
  Story Points : <completed_sp>/<total_sp> SP done (<pct_done>%) | <remaining_sp> SP remaining
  Stories      : <done_count>/<total_count> stories done
  Projection   : <projection>
  Velocity     : <daily_velocity:.1f> SP/day actual | <ideal_daily_rate:.1f> SP/day ideal

DELTA (last <days_back> day(s) — since <delta_since>)
  Completed    : <N> stories → Done (<SP> SP)
  Transitions  : <N> stories changed status
  Scope added  : <N> new stories added mid-sprint   [omit line if 0]

PR THROUGHPUT
  Sprint total : <total_prs_sprint> PRs merged over <sprint_days_elapsed> days
  Daily avg    : <team_avg_prs_per_day:.1f> PRs/day | Target: <team_size> PRs/day
  Status       : MEETING TARGET   [or BELOW TARGET]
  Window (<N>d): <prs_in_window> PRs merged

Report saved : sprint-reports/<sprint-number>-day<sprint_day>/report.md
============================================================
```

### Step 6: Save Markdown Report

Create `sprint-reports/<sprint-number>-day<sprint_day>/` directory if missing, then write `report.md`:

```markdown
# Sprint Progress Report

**Sprint**: <sprint_name> | **Day**: <sprint_day>/<sprint_total_days> | **Team**: <team_name>
**Generated**: <today> | **Delta window**: last <days_back> day(s)

---

## Sprint Health

| Metric | Value |
|--------|-------|
| Story Points Done | <completed_sp> / <total_sp> SP (<pct_done>%) |
| Stories Done | <done_count> / <total_count> |
| Days Elapsed / Remaining | <days_elapsed> / <days_remaining> |
| Velocity (actual) | <daily_velocity:.1f> SP/day |
| Velocity (ideal) | <ideal_daily_rate:.1f> SP/day |
| Projection | <projection> |

Progress: [▓▓▓▓▓░░░░░ N%]

---

## Delta — Last <days_back> Day(s)

### Stories Completed in Window
| Key | Summary | Assignee | SP |
|-----|---------|----------|----|

### Status Transitions in Window
| Key | Summary | From → To | Assignee |
|-----|---------|-----------|----------|

### Scope Added Mid-Sprint
| Key | Summary | Assignee | SP |
(or: _No scope additions in this window._)

---

## Throughput

### Daily Burndown
| Sprint Day | Date | Ideal SP (cum.) | Actual SP (cum.) | Stories Completed |
|-----------|------|-----------------|------------------|-------------------|

### This Week
- Stories completed this week: <N>
- SP completed this week: <weekly_sp>

---

## PR Throughput

**Sprint total**: <total_prs_sprint> PRs over <sprint_days_elapsed> days
**Daily average**: <team_avg_prs_per_day:.1f> PRs/day | **Target**: <team_size> PRs/day (1 per person)
**Status**: <MEETING TARGET / BELOW TARGET>

### PRs Merged in Delta Window
| PR | Repo | Author | Merged At | JIRA Story |
|----|------|--------|-----------|------------|

---

## All Sprint Issues

| Key | Summary | Status | Assignee | SP | Days in Status |
|-----|---------|--------|----------|----|----------------|
```

## Example Invocations

```
"Check sprint progress for DX-Platform-Pune"
→ days_back = 1 (default), last 24h delta

"Sprint progress for DX-Platform-Pune since 3 days"
→ days_back = 3, last 3 days delta

"How is the sprint going for DX-Platform-Pune this week?"
→ days_back = 7
```

## Troubleshooting

| Problem | Resolution |
|---------|-----------|
| Sprint start/end missing | Sprint dates are in `sprint` subfield of each issue — check `sprint.startDate` / `sprint.endDate` |
| Story points null for some issues | Default to 0; note count of unestimated issues in report |
| No PRs found matching DE- pattern | Verify team uses JIRA IDs in PR titles consistently |
| Changelog missing | Fall back to issue `created` date for days-in-status |
| `sprint-reports/` missing | `mkdir -p` before writing the report |
