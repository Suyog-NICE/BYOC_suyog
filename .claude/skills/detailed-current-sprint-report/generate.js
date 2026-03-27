#!/usr/bin/env node
/**
 * Sprint Report Generator
 *
 * Fetches Jira + GitHub data, computes all metrics, injects into template.html,
 * and writes a self-contained HTML file alongside the skill.
 *
 * Usage:
 *   node skills/detailed-current-sprint-report/generate.js --team "DX-Platform-Pune"
 *   node skills/detailed-current-sprint-report/generate.js --team "DX-Platform-Pune" --detailed --days-back 5
 *
 * Credentials are read automatically from .mcp.json (atlassian + github server envs).
 */

'use strict';

const https = require('https');
const fs    = require('fs');
const path  = require('path');

// ─── Load credentials from .mcp.json ────────────────────────────────────────

const mcpPath = path.resolve(__dirname, '../../../.mcp.json');
if (fs.existsSync(mcpPath)) {
  try {
    const mcp = JSON.parse(fs.readFileSync(mcpPath, 'utf8'));
    const servers = mcp.mcpServers || {};
    // Merge env blocks from all servers; process.env takes precedence if already set
    for (const server of Object.values(servers)) {
      if (server.env && typeof server.env === 'object') {
        for (const [key, val] of Object.entries(server.env)) {
          if (!process.env[key]) process.env[key] = val;
        }
      }
    }
  } catch (e) {
    // Non-fatal — fall back to environment
  }
}

// ─── CLI args ────────────────────────────────────────────────────────────────

const args = process.argv.slice(2);
function getArg(name) {
  const i = args.indexOf(name);
  return i !== -1 ? args[i + 1] : null;
}

const teamName = getArg('--team');
const detailed = args.includes('--detailed');
const daysBack = parseInt(getArg('--days-back') || '2', 10);

if (!teamName) {
  console.error('Error: --team is required. Example: --team "DX-Platform-Pune"');
  process.exit(1);
}

const JIRA_URL   = process.env.JIRA_URL || 'https://nice-ce-cxone-prod.atlassian.net';
const JIRA_USER  = process.env.JIRA_USERNAME;
const JIRA_TOKEN = process.env.JIRA_API_TOKEN;
const GH_TOKEN   = process.env.GITHUB_PERSONAL_ACCESS_TOKEN;

if (!JIRA_USER || !JIRA_TOKEN) {
  console.error('Error: JIRA_USERNAME and JIRA_API_TOKEN must be set in .env or environment.');
  process.exit(1);
}

// ─── HTTP helpers ─────────────────────────────────────────────────────────────

function request(options, body) {
  return new Promise((resolve, reject) => {
    const req = https.request(options, res => {
      let data = '';
      res.on('data', chunk => { data += chunk; });
      res.on('end', () => {
        if (res.statusCode >= 400) {
          reject(new Error(`HTTP ${res.statusCode} for ${options.path}: ${data.slice(0, 200)}`));
        } else {
          try { resolve(JSON.parse(data)); }
          catch (e) { reject(new Error(`JSON parse error: ${e.message}`)); }
        }
      });
    });
    req.on('error', reject);
    if (body) req.write(body);
    req.end();
  });
}

function jiraGet(path) {
  const auth = Buffer.from(`${JIRA_USER}:${JIRA_TOKEN}`).toString('base64');
  const url  = new URL(JIRA_URL);
  return request({
    hostname: url.hostname,
    path,
    method: 'GET',
    headers: {
      'Authorization': `Basic ${auth}`,
      'Accept': 'application/json',
    },
  });
}

function githubGet(path) {
  return request({
    hostname: 'api.github.com',
    path,
    method: 'GET',
    headers: {
      'Authorization': `Bearer ${GH_TOKEN}`,
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'dx-claude-sprint-report/1.0',
      'X-GitHub-Api-Version': '2022-11-28',
    },
  });
}

// ─── Jira fetch (paginated, with changelog) ──────────────────────────────────

async function fetchAllIssues(teamName) {
  const jql = encodeURIComponent(
    `project = DE AND sprint in openSprints() AND "Team Name" = "${teamName}" AND issuetype in (Bug, Story, Task)`
  );
  const fields = 'summary,status,assignee,issuelinks,customfield_10098,customfield_10020,customfield_10038,created';
  const allIssues = [];
  let startAt = 0;
  let total   = Infinity;

  while (startAt < total) {
    const data = await jiraGet(
      `/rest/api/3/search/jql?jql=${jql}&fields=${fields}&expand=changelog&maxResults=100&startAt=${startAt}`
    );
    if (allIssues.length === 0) total = data.total;
    allIssues.push(...data.issues);
    startAt += data.issues.length;
    if (data.issues.length === 0) break;
  }

  return allIssues;
}

// ─── GitHub PR fetch (paginated) ─────────────────────────────────────────────

async function fetchMergedPRs(since) {
  if (!GH_TOKEN) return [];
  const sinceDate = since.toISOString().slice(0, 10);
  let page = 1;
  const allPRs = [];

  while (true) {
    const q = encodeURIComponent(`org:BrandEmbassy is:pr is:merged merged:>=${sinceDate}`);
    const data = await githubGet(`/search/issues?q=${q}&per_page=100&page=${page}`);
    allPRs.push(...data.items);
    if (data.items.length < 100) break;
    page++;
  }

  return allPRs;
}

// ─── Metric computation ──────────────────────────────────────────────────────

const COMPLETED_STATUSES = new Set(['done', 'resolved', 'closed', "won't fix", 'removed', 'cancelled']);

function isCompleted(status) {
  return COMPLETED_STATUSES.has(status.toLowerCase());
}

function daysInStatus(issue) {
  const histories = (issue.changelog && issue.changelog.histories) || [];
  const statusChanges = histories
    .filter(h => h.items.some(i => i.field === 'status'))
    .sort((a, b) => new Date(b.created) - new Date(a.created));

  const ref = statusChanges.length > 0
    ? new Date(statusChanges[0].created)
    : new Date(issue.fields.created);

  return Math.floor((Date.now() - ref.getTime()) / 86400000);
}

function firstInProgressDate(issue) {
  const histories = (issue.changelog && issue.changelog.histories) || [];
  const entry = histories
    .filter(h => h.items.some(i => i.field === 'status' && i.toString.toLowerCase() === 'in progress'))
    .sort((a, b) => new Date(a.created) - new Date(b.created))[0];
  return entry ? new Date(entry.created) : null;
}

function firstDoneDate(issue) {
  const histories = (issue.changelog && issue.changelog.histories) || [];
  const entry = histories
    .filter(h => h.items.some(i => i.field === 'status' && isCompleted(i.toString)))
    .sort((a, b) => new Date(a.created) - new Date(b.created))[0];
  return entry ? new Date(entry.created) : null;
}

function buildStatusBreakdown(issues) {
  const COLOR_MAP = {
    'to do':       '#94a3b8',
    'open':        '#94a3b8',
    'in progress': '#3b82f6',
    'in review':   '#8b5cf6',
    'done':        '#22c55e',
    'resolved':    '#22c55e',
    'closed':      '#22c55e',
  };
  const counts = {};
  issues.forEach(i => {
    const s = i.fields.status.name;
    counts[s] = (counts[s] || 0) + 1;
  });
  return Object.entries(counts).map(([label, count]) => ({
    label,
    count,
    color: COLOR_MAP[label.toLowerCase()] || '#64748b',
  }));
}

// ─── Main ────────────────────────────────────────────────────────────────────

async function main() {
  console.log(`Fetching sprint data for team: ${teamName}…`);

  // 1. Fetch issues
  const issues = await fetchAllIssues(teamName);
  if (issues.length === 0) {
    console.error(`No open sprint issues found for team "${teamName}".`);
    process.exit(1);
  }
  console.log(`  Fetched ${issues.length} issues`);

  // 2. Extract sprint metadata
  const sprintMeta = (issues[0].fields.customfield_10020 || [])
    .find(s => s.state === 'active') || issues[0].fields.customfield_10020?.[0];
  if (!sprintMeta) {
    console.error('Could not extract sprint metadata from issues.');
    process.exit(1);
  }
  const sprintStart = new Date(sprintMeta.startDate);
  const sprintEnd   = new Date(sprintMeta.endDate);
  const now         = new Date();

  // 3. Core metrics
  const completedIssues = issues.filter(i => isCompleted(i.fields.status.name));
  const totalIssues     = issues.length;
  const completedCount  = completedIssues.length;
  const progressPct     = Math.floor(completedCount / totalIssues * 100);

  const totalSP     = issues.reduce((s, i) => s + (i.fields.customfield_10038 || 0), 0);
  const completedSP = completedIssues.reduce((s, i) => s + (i.fields.customfield_10038 || 0), 0);
  const remainingSP = totalSP - completedSP;

  const daysElapsed   = Math.max(1, Math.floor((now - sprintStart) / 86400000));
  const daysRemaining = Math.max(0, Math.ceil((sprintEnd - now) / 86400000));
  const sprintTotalDays = Math.floor((sprintEnd - sprintStart) / 86400000);

  const dailyVelocityIssues = completedCount / daysElapsed;
  const dailyVelocitySP     = totalSP > 0 ? completedSP / daysElapsed : 0;
  const idealDailyRateSP    = totalSP > 0 ? totalSP / sprintTotalDays : 0;

  let projectedFinish;
  let onTrackStatus;
  if (dailyVelocityIssues === 0) {
    onTrackStatus   = 'no_data';
    projectedFinish = new Date(sprintEnd.getTime() + 30 * 86400000); // placeholder
  } else {
    const remainingIssues = totalIssues - completedCount;
    const daysToFinish    = Math.ceil(remainingIssues / dailyVelocityIssues);
    projectedFinish = new Date(now.getTime() + daysToFinish * 86400000);
    const daysOver = Math.ceil((projectedFinish - sprintEnd) / 86400000);
    if (daysOver <= 0)     onTrackStatus = 'on_track';
    else if (daysOver <= 3) onTrackStatus = 'at_risk';
    else                    onTrackStatus = 'off_track';
  }

  // 4. Per-issue derived fields
  const issueWithDays = issues.map(i => {
    const days = daysInStatus(i);
    const links = (i.fields.issuelinks || []).filter(l => {
      const linked = l.inwardIssue || l.outwardIssue;
      return l.type.name.toLowerCase().includes('block') && linked &&
        !isCompleted(linked.fields?.status?.name || '');
    });
    return { ...i, _daysInStatus: days, _blocked: links.length > 0 };
  });

  // 5. Concerning issues (non-completed, days_in_status >= 5)
  const concerningIssues = issueWithDays
    .filter(i => !isCompleted(i.fields.status.name) && i._daysInStatus >= 5)
    .sort((a, b) => b._daysInStatus - a._daysInStatus)
    .map(i => ({
      key:            i.key,
      summary:        i.fields.summary,
      assignee:       i.fields.assignee?.displayName || 'Unassigned',
      days_in_status: i._daysInStatus,
      status:         i.fields.status.name,
      blocked:        i._blocked,
    }));

  // 6. Wins (completed, In Progress → Done <= 5 days)
  const wins = completedIssues
    .map(i => {
      const ipDate   = firstInProgressDate(i);
      const doneDate = firstDoneDate(i);
      if (!ipDate || !doneDate) return null;
      const daysToDone = Math.ceil((doneDate - ipDate) / 86400000);
      if (daysToDone > 5) return null;
      return {
        key:          i.key,
        summary:      i.fields.summary,
        assignee:     i.fields.assignee?.displayName || 'Unassigned',
        days_to_done: daysToDone,
      };
    })
    .filter(Boolean);

  // 7. Blocked issues
  const blockedIssues = issueWithDays
    .filter(i => i._blocked)
    .flatMap(i => {
      const links = (i.fields.issuelinks || []).filter(l => {
        const linked = l.inwardIssue || l.outwardIssue;
        return l.type.name.toLowerCase().includes('block') && linked &&
          !isCompleted(linked.fields?.status?.name || '');
      });
      return links.map(l => {
        const blocker = l.inwardIssue || l.outwardIssue;
        return {
          key:             i.key,
          summary:         i.fields.summary,
          assignee:        i.fields.assignee?.displayName || 'Unassigned',
          blocker_key:     blocker.key,
          blocker_summary: blocker.fields?.summary || '',
          blocker_status:  blocker.fields?.status?.name || '',
        };
      });
    });

  // 8. Assignee breakdown
  const assigneeMap = {};
  issueWithDays.forEach(i => {
    const name = i.fields.assignee?.displayName || 'Unassigned';
    if (!assigneeMap[name]) assigneeMap[name] = { name, issues: 0, sp: 0, concerning: 0, completed: 0, sp_done: 0 };
    const a = assigneeMap[name];
    a.issues++;
    a.sp += i.fields.customfield_10038 || 0;
    if (isCompleted(i.fields.status.name)) {
      a.completed++;
      a.sp_done += i.fields.customfield_10038 || 0;
    }
    if (!isCompleted(i.fields.status.name) && i._daysInStatus >= 5) a.concerning++;
  });
  const assignees = Object.values(assigneeMap);

  // 9. Delta (detailed mode)
  let delta = null;
  if (detailed) {
    const deltaSince = new Date(now.getTime() - daysBack * 86400000);
    const completedInWindow = issues.filter(i => {
      const doneDate = firstDoneDate(i);
      return doneDate && doneDate >= deltaSince;
    });
    const transitionsInWindow = issues.filter(i => {
      const histories = (i.changelog && i.changelog.histories) || [];
      return histories.some(h =>
        new Date(h.created) >= deltaSince &&
        h.items.some(item => item.field === 'status')
      );
    });
    const scopeAdded = issues.filter(i => new Date(i.fields.created) >= deltaSince);

    delta = {
      completed_count:    completedInWindow.length,
      completed_sp:       completedInWindow.reduce((s, i) => s + (i.fields.customfield_10038 || 0), 0),
      transitions_count:  transitionsInWindow.length,
      scope_added_count:  scopeAdded.length,
      since:              deltaSince.toISOString().slice(0, 10),
    };
  }

  // 10. PR throughput (detailed mode)
  let prThroughput = null;
  if (detailed && GH_TOKEN) {
    console.log('  Fetching GitHub PRs…');
    const sprintIssueKeys = new Set(issues.map(i => i.key));
    const allPRs          = await fetchMergedPRs(sprintStart);
    const deltaSince      = new Date(now.getTime() - daysBack * 86400000);

    const linkedPRs = allPRs.filter(pr => {
      const m = pr.title.match(/DE-\d+/);
      return m && sprintIssueKeys.has(m[0]);
    });

    const teamSize   = new Set(assignees.filter(a => a.name !== 'Unassigned').map(a => a.name)).size;
    const avgPerDay  = linkedPRs.length / daysElapsed;
    const windowPRs  = linkedPRs.filter(pr => new Date(pr.pull_request?.merged_at) >= deltaSince);

    prThroughput = {
      sprint_total:    linkedPRs.length,
      days_elapsed:    daysElapsed,
      avg_per_day:     avgPerDay,
      target_per_day:  teamSize,
      window_count:    windowPRs.length,
      meeting_target:  avgPerDay >= teamSize,
    };
    console.log(`  Found ${linkedPRs.length} sprint-linked PRs`);
  }

  // 11. Assemble data object
  const sprintData = {
    team_name:    teamName,
    sprint: {
      name:      sprintMeta.name,
      number:    sprintMeta.name.split(' ')[0],
      startDate: sprintMeta.startDate,
      endDate:   sprintMeta.endDate,
    },
    generated_at: now.toISOString(),
    detailed,
    days_back:    daysBack,
    metrics: {
      total_issues:           totalIssues,
      completed_issues:       completedCount,
      progress_pct:           progressPct,
      total_sp:               totalSP,
      completed_sp:           completedSP,
      remaining_sp:           remainingSP,
      days_elapsed:           daysElapsed,
      days_remaining:         daysRemaining,
      sprint_total_days:      sprintTotalDays,
      daily_velocity_issues:  dailyVelocityIssues,
      daily_velocity_sp:      dailyVelocitySP,
      ideal_daily_rate_sp:    idealDailyRateSP,
      projected_finish:       projectedFinish.toISOString().slice(0, 10),
      on_track_status:        onTrackStatus,
    },
    status_breakdown: buildStatusBreakdown(issues),
    assignees,
    concerning_issues: concerningIssues,
    wins,
    blocked_issues:    blockedIssues,
    delta,
    pr_throughput:     prThroughput,
  };

  // 12. Render template
  const templatePath = path.join(__dirname, 'template.html');
  const template     = fs.readFileSync(templatePath, 'utf8');
  const html         = template.replace('{{SPRINT_DATA_JSON}}', JSON.stringify(sprintData, null, 2));

  // 13. Write output
  const sprintNumber = sprintData.sprint.number.replace(/[^a-zA-Z0-9._-]/g, '_');
  const sprintDay    = `day-${daysElapsed}`;
  const teamSlug     = teamName.replace(/[^a-zA-Z0-9-]/g, '-').toLowerCase();
  const outDir       = path.join(process.cwd(), 'tmp', 'sprint-reports', sprintNumber, sprintDay);
  const outFile      = path.join(outDir, `${teamSlug}-sprint-report.html`);

  fs.mkdirSync(outDir, { recursive: true });
  fs.writeFileSync(outFile, html, 'utf8');

  console.log(`\n✅ Sprint report generated`);
  console.log(`📊 Sprint report saved → Open Report: computer://${outFile}`);
  console.log(`   Path: ${outFile}`);
}

main().catch(err => {
  console.error('Fatal error:', err.message);
  process.exit(1);
});
