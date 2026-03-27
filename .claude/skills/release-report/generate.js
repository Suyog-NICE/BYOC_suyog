#!/usr/bin/env node
/**
 * Release Progress Report Generator
 *
 * Fetches Jira epics (3 discovery patterns), changelogs, and story counts.
 * Computes Gantt bar positions, overdue flags, alerts, and predictions.
 * Injects everything into template.html as a single JSON blob and writes a
 * versioned, self-contained HTML snapshot.
 *
 * Usage:
 *   node skills/release-progress-report/generate.js --team "DX-Platform-Pune" --version "26.2"
 *   node skills/release-progress-report/generate.js --team "DX-Platform-Pune" --version "26.1" --overdue-days 43
 *
 * Credentials are read from .mcp.json (same as sprint report skill).
 */

'use strict';

const https = require('https');
const fs    = require('fs');
const path  = require('path');

// ─── Credentials ─────────────────────────────────────────────────────────────

const mcpPath = path.resolve(__dirname, '../../../.mcp.json');
if (fs.existsSync(mcpPath)) {
  try {
    const mcp = JSON.parse(fs.readFileSync(mcpPath, 'utf8'));
    for (const server of Object.values(mcp.mcpServers || {})) {
      if (server.env && typeof server.env === 'object') {
        for (const [k, v] of Object.entries(server.env)) {
          if (!process.env[k]) process.env[k] = v;
        }
      }
    }
  } catch (_) { /* non-fatal */ }
}

// ─── CLI ─────────────────────────────────────────────────────────────────────

const args = process.argv.slice(2);

function getArg(name) {
  const i = args.indexOf(name);
  return i !== -1 ? args[i + 1] : null;
}

const teamName    = getArg('--team');
const versionStr  = getArg('--version');
const overdueDays = parseInt(getArg('--overdue-days') || '43', 10);
const projectKey  = 'DE';

if (!teamName || !versionStr) {
  console.error('Usage: node generate.js --team "DX-Platform-Pune" --version "26.2"');
  console.error('       node generate.js --team "DX-Platform-Pune" --version "26.1" --overdue-days 43');
  process.exit(1);
}

const JIRA_BASE  = (process.env.JIRA_URL || 'https://nice-ce-cxone-prod.atlassian.net').replace(/\/$/, '');
const JIRA_USER  = process.env.JIRA_USERNAME;
const JIRA_TOKEN = process.env.JIRA_API_TOKEN;

if (!JIRA_USER || !JIRA_TOKEN) {
  console.error('Error: JIRA_USERNAME and JIRA_API_TOKEN must be set in environment or .mcp.json.');
  process.exit(1);
}

// ─── HTTP ─────────────────────────────────────────────────────────────────────

function httpsGet(urlStr) {
  return new Promise((resolve, reject) => {
    const url     = new URL(urlStr);
    const auth    = Buffer.from(`${JIRA_USER}:${JIRA_TOKEN}`).toString('base64');
    const options = {
      hostname: url.hostname,
      path:     url.pathname + url.search,
      method:   'GET',
      headers:  { 'Authorization': `Basic ${auth}`, 'Accept': 'application/json' },
    };
    const req = https.request(options, res => {
      let data = '';
      res.on('data', c => data += c);
      res.on('end', () => {
        if (res.statusCode >= 400) {
          reject(new Error(`HTTP ${res.statusCode}: ${url.pathname}\n${data.slice(0, 400)}`));
        } else {
          try { resolve(JSON.parse(data)); }
          catch (e) { reject(new Error(`JSON parse error at ${url.pathname}: ${e.message}`)); }
        }
      });
    });
    req.on('error', reject);
    req.end();
  });
}

// ─── Jira search — paginated, supports expand=changelog ──────────────────────

async function searchJira(jql, fields, expand) {
  const maxResults = expand ? 25 : 100; // smaller pages when fetching changelogs
  const buildUrl = (startAt) => {
    let url = `${JIRA_BASE}/rest/api/3/search/jql`
            + `?jql=${encodeURIComponent(jql)}`
            + `&fields=${encodeURIComponent(fields)}`
            + `&maxResults=${maxResults}&startAt=${startAt}`;
    if (expand) url += `&expand=${expand}`;
    return url;
  };

  // First page reveals total; then fire all remaining pages in parallel
  const first = await httpsGet(buildUrl(0));
  const all   = [...first.issues];
  const remaining = [];
  for (let s = first.issues.length; s < first.total; s += maxResults) remaining.push(s);
  if (remaining.length > 0) {
    const pages = await Promise.all(remaining.map(s => httpsGet(buildUrl(s))));
    for (const p of pages) all.push(...p.issues);
  }

  return all;
}

// ─── Version fetch ────────────────────────────────────────────────────────────

async function fetchVersionInfo() {
  console.log(`  Fetching version info for "${versionStr}" in project ${projectKey}…`);
  const url  = `${JIRA_BASE}/rest/api/3/project/${projectKey}/versions`;
  const list = await httpsGet(url);

  // Match exact name first, then partial
  const ver = list.find(v => v.name === versionStr)
           || list.find(v => v.name.includes(versionStr));

  if (!ver) {
    const names = list.map(v => v.name).join(', ');
    throw new Error(`Version "${versionStr}" not found in ${projectKey}. Available: ${names}`);
  }
  if (!ver.startDate || !ver.releaseDate) {
    throw new Error(`Version "${ver.name}" is missing startDate or releaseDate in Jira. Please set both.`);
  }
  return { versionInfo: ver, allVersions: list };
}

// ─── Release history — epic counts for previous N versions ───────────────────

async function fetchEpicCountForVersion(verName) {
  const SIMPLE_FIELDS = 'summary,status,customfield_11595,parent';

  // Patterns A, B-step-1 (caps), and C are independent — run in parallel
  const [a, caps, cRaw] = await Promise.all([
    // Pattern A: direct Target Release
    searchJira(
      `project = ${projectKey} AND issuetype = Epic AND "Target Release" = "${verName}" AND "Team Name" = "${teamName}" AND status != "Removed"`,
      SIMPLE_FIELDS
    ),
    // Pattern B step 1: find capabilities with Target Release
    searchJira(
      `project = ${projectKey} AND issuetype = Capability AND "Target Release" = "${verName}"`,
      'summary'
    ),
    // Pattern C: team epics with no Target Release
    searchJira(
      `project = ${projectKey} AND issuetype = Epic AND "Team Name" = "${teamName}" AND "Target Release" is EMPTY`,
      SIMPLE_FIELDS
    ),
  ]);

  // Pattern B step 2: get child epics under found capabilities (depends on step 1)
  let b = [];
  if (caps.length > 0) {
    const capKeys = caps.map(c => c.key).join(',');
    const raw = await searchJira(
      `project = ${projectKey} AND issuetype = Epic AND parent in (${capKeys}) AND "Team Name" = "${teamName}" AND status != "Removed"`,
      SIMPLE_FIELDS
    );
    b = raw.filter(e => {
      const tr = (e.fields.customfield_11595 || {}).value;
      return !tr || tr === verName;
    });
  }

  // Pattern C filter: parent cap name contains version string
  const c = cRaw.filter(e => {
    const capName = (((e.fields || {}).parent || {}).fields || {}).summary || '';
    return capName.toLowerCase().includes(verName.toLowerCase());
  });

  // Deduplicate + exclude Removed/Cancelled
  const seen = new Map();
  for (const epic of [...a, ...b, ...c]) {
    if (!seen.has(epic.key)) seen.set(epic.key, epic);
  }
  const EXCLUDED = new Set(['removed', 'cancelled']);
  const count = Array.from(seen.values()).filter(e => {
    const status = ((e.fields.status && e.fields.status.name) || '').toLowerCase();
    return !EXCLUDED.has(status);
  }).length;

  console.log(`    ${verName}: ${a.length}A + ${b.length}B + ${c.length}C = ${count} unique`);
  return count;
}

async function fetchPrevReleaseHistory(allVersions) {
  // Sort versions numerically by "XX.Y" pattern; fall back to releaseDate
  function numericKey(name) {
    const m = name.match(/^(\d+)\.(\d+)$/);
    return m ? parseInt(m[1], 10) * 1000 + parseInt(m[2], 10) : null;
  }

  const sorted = allVersions
    .filter(v => numericKey(v.name) !== null)
    .sort((a, b) => numericKey(a.name) - numericKey(b.name));

  const currentIdx = sorted.findIndex(v => v.name === versionStr);
  if (currentIdx <= 0) return [];

  const prev = sorted.slice(Math.max(0, currentIdx - 3), currentIdx);
  console.log(`\nFetching release history for: ${prev.map(v => v.name).join(', ')}…`);

  const counts = await Promise.all(prev.map(v => fetchEpicCountForVersion(v.name)));
  return prev.map((v, i) => ({ version: v.name, count: counts[i] }));
}

// ─── Epic discovery — 3 patterns ─────────────────────────────────────────────

const EPIC_FIELDS = 'summary,status,assignee,parent,customfield_11595';

async function fetchEpicsPatternA() {
  // Epics with Target Release set directly on the epic
  const jql = `project = ${projectKey} AND issuetype = Epic`
            + ` AND "Target Release" = "${versionStr}"`
            + ` AND "Team Name" = "${teamName}"`
            + ` AND status != "Removed"`;
  const epics = await searchJira(jql, EPIC_FIELDS, 'changelog');
  console.log(`  Pattern A (direct Target Release): ${epics.length} epics`);
  return epics;
}

async function fetchEpicsPatternB() {
  // Find capabilities with Target Release set, then get their team's child epics
  const capJql = `project = ${projectKey} AND issuetype = Capability`
               + ` AND "Target Release" = "${versionStr}"`;
  const caps   = await searchJira(capJql, 'summary');
  if (caps.length === 0) {
    console.log('  Pattern B (via capability Target Release): 0 capabilities found');
    return [];
  }

  const capKeys = caps.map(c => c.key).join(',');
  const jql     = `project = ${projectKey} AND issuetype = Epic`
                + ` AND parent in (${capKeys})`
                + ` AND "Team Name" = "${teamName}"`
                + ` AND status != "Removed"`;
  const raw   = await searchJira(jql, EPIC_FIELDS, 'changelog');
  // Exclude epics explicitly tagged to a DIFFERENT version (e.g. 26.1 epic under a 26.2 cap)
  const epics = raw.filter(e => {
    const tr = (e.fields.customfield_11595 || {}).value;
    return !tr || tr === versionStr;
  });
  console.log(`  Pattern B (${caps.length} capabilities → team epics): ${epics.length} epics`);
  return epics;
}

async function fetchEpicsPatternC() {
  // Find team epics that have NO Target Release set (Pattern A already covers those that do).
  // Filter to only those whose parent capability name contains the version string — this
  // catches NFR / misc capabilities like "NFR – Platform 26.2 (invest 20% of capacity)"
  // that omit the Target Release field in Jira but are clearly scoped to this release.
  const jql   = `project = ${projectKey} AND issuetype = Epic`
              + ` AND "Team Name" = "${teamName}"`
              + ` AND "Target Release" is EMPTY`
              + ` AND status != "Removed"`;
  const epics = await searchJira(jql, EPIC_FIELDS, 'changelog');

  const inVersion = epics.filter(e => {
    const capName = (((e.fields || {}).parent || {}).fields || {}).summary || '';
    return capName.toLowerCase().includes(versionStr.toLowerCase());
  });

  console.log(`  Pattern C (team epics, no fixVersion): ${epics.length} raw → ${inVersion.length} with version-named cap`);
  return inVersion;
}

async function fetchEpicsPatternD(releaseStart, releaseEnd) {
  // Capabilities with Team Name set to this team (no fixVersion, no version in name).
  // Include child epics only if they were In Progress during the release window.
  // Catches any remaining epics not found by A/B/C.
  const capJql = `project = ${projectKey} AND issuetype = Capability`
               + ` AND "Team Name" = "${teamName}"`;
  const caps   = await searchJira(capJql, 'summary');
  if (caps.length === 0) return [];

  const capKeys = caps.map(c => c.key).join(',');
  const jql     = `project = ${projectKey} AND issuetype = Epic`
                + ` AND parent in (${capKeys})`
                + ` AND "Team Name" = "${teamName}"`
                + ` AND status != "Removed"`;
  const epics   = await searchJira(jql, EPIC_FIELDS, 'changelog');

  const winStart = new Date(releaseStart.getTime() - 60 * 86400000);
  const winEnd   = new Date(releaseEnd.getTime()   + 60 * 86400000);

  const inWindow = epics.filter(epic => {
    // Exclude epics explicitly tagged to a different version
    const tr = (epic.fields.customfield_11595 || {}).value;
    if (tr && tr !== versionStr) return false;
    const { inProgressDate } = extractDates(epic);
    return inProgressDate && inProgressDate >= winStart && inProgressDate <= winEnd;
  });

  console.log(`  Pattern D (team caps, ${caps.length} caps): ${epics.length} raw → ${inWindow.length} within release window`);
  return inWindow;
}

async function fetchAllEpics(releaseStart, releaseEnd) {
  const [a, b, c, d] = await Promise.all([
    fetchEpicsPatternA(),
    fetchEpicsPatternB(),
    fetchEpicsPatternC(),
    fetchEpicsPatternD(releaseStart, releaseEnd),
  ]);

  // Deduplicate by key — first occurrence wins (keeps changelog already fetched)
  const seen = new Map();
  for (const epic of [...a, ...b, ...c, ...d]) {
    if (!seen.has(epic.key)) seen.set(epic.key, epic);
  }

  // Exclude epics with "Removed" or "Cancelled" status — these were explicitly
  // dropped from the release and should not appear in the report.
  const EXCLUDED_STATUSES = new Set(['removed', 'cancelled']);
  const unique = Array.from(seen.values()).filter(e => {
    const statusName = (e.fields.status && e.fields.status.name || '').toLowerCase();
    return !EXCLUDED_STATUSES.has(statusName);
  });

  console.log(`  Total unique epics found: ${unique.length}`);
  return unique;
}

// ─── Story fetch ──────────────────────────────────────────────────────────────

async function fetchStoriesForEpics(epicKeys) {
  if (epicKeys.length === 0) return [];
  const keysStr = epicKeys.join(',');
  const fields  = 'summary,status,assignee,customfield_10038,customfield_10014,parent';

  // Try classic Epic Link field first (works on most Jira Cloud classic projects)
  try {
    const jql    = `project = ${projectKey} AND issuetype in (Story, Task, Bug)`
                 + ` AND "Epic Link" in (${keysStr})`;
    const stories = await searchJira(jql, fields);
    console.log(`  Fetched ${stories.length} stories (via Epic Link)`);
    return stories;
  } catch (_) {
    // Fall back to parent-field (next-gen Jira)
    console.log('  Epic Link query failed, retrying with parent field…');
    const jql    = `project = ${projectKey} AND issuetype in (Story, Task, Bug)`
                 + ` AND parent in (${keysStr})`;
    const stories = await searchJira(jql, fields);
    console.log(`  Fetched ${stories.length} stories (via parent field)`);
    return stories;
  }
}

// ─── Status classification ────────────────────────────────────────────────────

const STATUS_MAP = Object.fromEntries([
  ...['done', 'resolved', 'closed', "won't fix", 'cancelled', 'removed', 'fixed']
      .map(s => [s, 'done']),
  ...['validation', 'in validation', 'in review', 'ready for qa',
      'qa', 'testing', 'code review', 'ready for review', 'review']
      .map(s => [s, 'validation']),
  ...['in progress', 'in development', 'development', 'active']
      .map(s => [s, 'in_progress']),
]);

function classifyStatus(name) {
  return STATUS_MAP[(name || '').toLowerCase().trim()] ?? 'not_started';
}

// ─── Changelog analysis ───────────────────────────────────────────────────────

function extractDates(issue) {
  const histories = (issue.changelog && issue.changelog.histories) || [];

  // Sort ascending: find FIRST occurrence of each significant transition
  const statusHistories = histories
    .filter(h => h.items.some(i => i.field === 'status'))
    .sort((a, b) => new Date(a.created) - new Date(b.created));

  let inProgressDate = null;
  let validationDate = null;
  let doneDate       = null;

  for (const h of statusHistories) {
    const item = h.items.find(i => i.field === 'status');
    if (!item) continue;
    const to   = classifyStatus(item.toString);
    const when = new Date(h.created);

    if (to === 'in_progress' && !inProgressDate) inProgressDate = when;
    if (to === 'validation'  && !validationDate) validationDate = when;
    if (to === 'done'        && !doneDate)        doneDate       = when;
  }

  return { inProgressDate, validationDate, doneDate };
}

// ─── Gantt bar computation ────────────────────────────────────────────────────

function dateToPct(date, releaseStart, totalDays) {
  const days = Math.round((date - releaseStart) / 86400000);
  return Math.max(0, Math.min(100, days / totalDays * 100));
}

/**
 * Returns a gantt descriptor with an array of bars to render.
 * Each bar: { color, left_pct, width_pct, label, radius }
 *   color:  'done' | 'overdue' | 'inprogress' | 'validation'
 *   radius: 'both' | 'left' | 'right' | 'none'
 */
function computeGanttBars(dates, epicStatus, releaseStart, totalDays, today) {
  const { inProgressDate, validationDate, doneDate } = dates;

  if (!inProgressDate) {
    // Never started — parent renders pending-bar or activity-bar
    return { type: 'not_started', is_overdue: false, bars: [] };
  }

  const ipStartPct = dateToPct(inProgressDate, releaseStart, totalDays);

  if (validationDate) {
    // Split bar: In-Progress phase + Validation phase
    const ipEndPct  = dateToPct(validationDate, releaseStart, totalDays);
    const ipDays    = Math.round((validationDate - inProgressDate) / 86400000);
    const isOver    = ipDays > overdueDays;

    const valEndDate = doneDate || today;
    const valEndPct  = Math.min(100, dateToPct(valEndDate, releaseStart, totalDays));
    const valDays    = Math.max(0, Math.round((valEndDate - validationDate) / 86400000));

    return {
      type:       doneDate ? 'done' : 'validation',
      is_overdue: isOver,
      bars: [
        {
          color:     isOver ? 'overdue' : 'inprogress',
          left_pct:  ipStartPct,
          width_pct: Math.max(0.5, ipEndPct - ipStartPct),
          label:     `${ipDays}d${isOver ? ' 🔴' : ''}`,
          radius:    'left',
        },
        {
          color:     'validation',
          left_pct:  ipEndPct,
          width_pct: Math.max(0.5, valEndPct - ipEndPct),
          label:     `${valDays}d`,
          radius:    'right',
        },
      ],
    };
  }

  if (doneDate) {
    // Single done bar
    const endPct = dateToPct(doneDate, releaseStart, totalDays);
    const days   = Math.round((doneDate - inProgressDate) / 86400000);
    const isOver = days > overdueDays;
    return {
      type:       'done',
      is_overdue: isOver,
      bars: [{
        color:     isOver ? 'overdue' : 'done',
        left_pct:  ipStartPct,
        width_pct: Math.max(0.5, endPct - ipStartPct),
        label:     `${days}d${isOver ? ' 🔴' : ' ✓'}`,
        radius:    'both',
      }],
    };
  }

  // Currently in progress (no validation date, no done date)
  const todayPct = Math.min(100, dateToPct(today, releaseStart, totalDays));
  const days     = Math.round((today - inProgressDate) / 86400000);
  const isOver   = days > overdueDays;

  return {
    type:       'in_progress',
    is_overdue: isOver,
    bars: [{
      color:     isOver ? 'overdue' : 'inprogress',
      left_pct:  ipStartPct,
      width_pct: Math.max(0.5, todayPct - ipStartPct),
      label:     days === 0 ? 'Just started' : `${days}d${isOver ? ' 🔴' : ''}`,
      radius:    'both',
    }],
  };
}

// ─── Per-epic computation ─────────────────────────────────────────────────────

function computeEpicData(epic, allStories, releaseStart, releaseEnd, today, totalDays) {
  const dates      = extractDates(epic);
  const epicStatus = classifyStatus(epic.fields.status.name);
  const gantt      = computeGanttBars(dates, epicStatus, releaseStart, totalDays, today);

  // Stories belonging to this epic (via Epic Link field or parent field)
  const epicStories = allStories.filter(s => {
    const epicLink = s.fields.customfield_10014; // classic Jira Epic Link
    const parent   = s.fields.parent && s.fields.parent.key;
    return epicLink === epic.key || parent === epic.key;
  });

  const storyStats = { total: epicStories.length, done: 0, in_progress: 0, validation: 0, not_started: 0 };
  for (const s of epicStories) {
    storyStats[classifyStatus(s.fields.status.name)]++;
  }

  const daysActive = dates.inProgressDate
    ? Math.round(((dates.doneDate || today) - dates.inProgressDate) / 86400000)
    : 0;

  // Flag: epic is "New" but stories are actively being worked
  const hasStoryActivity = epicStatus === 'not_started'
    && (storyStats.in_progress + storyStats.done + storyStats.validation) > 0;

  return {
    key:              epic.key,
    summary:          epic.fields.summary,
    assignee:         epic.fields.assignee ? epic.fields.assignee.displayName : 'Unassigned',
    status:           epic.fields.status.name,
    status_type:      epicStatus,
    in_progress_date: dates.inProgressDate ? dates.inProgressDate.toISOString().slice(0, 10) : null,
    validation_date:  dates.validationDate  ? dates.validationDate.toISOString().slice(0, 10)  : null,
    done_date:        dates.doneDate        ? dates.doneDate.toISOString().slice(0, 10)        : null,
    days_active:      daysActive,
    is_overdue:       gantt.is_overdue,
    has_story_activity: hasStoryActivity,
    jira_url:         `${JIRA_BASE}/browse/${epic.key}`,
    stories:          storyStats,
    gantt,
  };
}

// ─── Summary ──────────────────────────────────────────────────────────────────

function buildSummary(epicData) {
  const s = { total: epicData.length, done: 0, validation: 0, in_progress: 0, not_started: 0, overdue: 0 };
  for (const e of epicData) {
    s[e.status_type]++;
    if (e.is_overdue) s.overdue++;
  }
  return s;
}

// ─── Alerts ───────────────────────────────────────────────────────────────────

function buildAlerts(epicData, today, releaseEnd) {
  const daysLeft = Math.max(0, Math.round((releaseEnd - today) / 86400000));
  const alerts   = [];

  for (const e of epicData) {
    // Open epic exceeded overdue threshold
    if (e.is_overdue && e.status_type !== 'done') {
      alerts.push({
        severity: 'red',
        title:    `🔴 ${e.key} — Exceeded ${overdueDays}-Day Threshold (${e.days_active}d active)`,
        key:      e.key,
        summary:  e.summary,
        assignee: e.assignee,
        points: [
          `${e.summary} — Assignee: ${e.assignee}`,
          `Active for ${e.days_active} days (threshold: ${overdueDays}d). Current status: ${e.status}.`,
          `${daysLeft} days remain in release.`,
        ],
        action: `Investigate blockers immediately. Assess whether the epic will close before release end.`,
      });
    }

    // Done epic that took too long (historical note)
    if (e.is_overdue && e.status_type === 'done') {
      alerts.push({
        severity: 'orange',
        title:    `🔶 ${e.key} — Done but Exceeded ${overdueDays} Days (${e.days_active}d)`,
        key:      e.key,
        summary:  e.summary,
        assignee: e.assignee,
        points: [
          `${e.summary} — Assignee: ${e.assignee}`,
          `Completed after ${e.days_active} days — exceeded the ${overdueDays}-day threshold.`,
          `Epic is now Done (closed ${e.done_date}).`,
        ],
        action: `Review complexity for future planning. Consider breaking similar work into smaller epics.`,
      });
    }

    // Not started with little time left
    if (e.status_type === 'not_started' && !e.has_story_activity && daysLeft < 20 && daysLeft > 0) {
      alerts.push({
        severity: 'red',
        title:    `🔴 ${e.key} — Not Started, ${daysLeft} Days Left`,
        key:      e.key,
        summary:  e.summary,
        assignee: e.assignee,
        points: [
          `${e.summary} — Assignee: ${e.assignee}`,
          `No work started. ${e.stories.total} stories all pending.`,
          `Completing ${e.stories.total} stories + epic closure in ${daysLeft} days requires ~${(e.stories.total / daysLeft).toFixed(1)} stories/day.`,
        ],
        action: `Decide: start immediately with focused effort or carry to next release.`,
      });
    }

    // Epic status not updated despite story activity
    if (e.has_story_activity) {
      alerts.push({
        severity: 'orange',
        title:    `🔶 ${e.key} — Epic Status Not Updated`,
        key:      e.key,
        summary:  e.summary,
        assignee: e.assignee,
        points: [
          `${e.summary} — Assignee: ${e.assignee}`,
          `Epic status = "${e.status}" but ${e.stories.done} stories are Done and ${e.stories.in_progress} are In Progress.`,
          `Active work is happening but the epic has not been moved to In Progress.`,
        ],
        action: `Move epic to "In Progress" in Jira to reflect actual work happening.`,
      });
    }
  }

  return alerts;
}

// ─── Predictions ─────────────────────────────────────────────────────────────

function buildPredictions(epicData, today, releaseEnd) {
  const daysLeft  = Math.max(0, Math.round((releaseEnd - today) / 86400000));
  const openEpics = epicData.filter(e => e.status_type !== 'done');
  const preds     = [];

  for (const e of openEpics) {
    const { total, done, in_progress, validation, not_started } = e.stories;
    const remaining  = total - done;
    const activeDays = Math.max(1, e.days_active);
    const velocity   = done > 0 ? (done / activeDays) : 0; // stories/day

    let estimate, color;

    if (e.status_type === 'validation') {
      const urgency = daysLeft < 7 ? 'red' : 'orange';
      estimate = `Dev complete — awaiting QA sign-off. Must close before release end.`;
      color    = urgency;
    } else if (total === 0) {
      estimate = `No stories linked to this epic — cannot predict.`;
      color    = 'orange';
    } else if (remaining === 0) {
      estimate = `All ${total} stories done — epic closure in Jira pending.`;
      color    = 'green';
    } else if (velocity === 0) {
      estimate = `No completed stories yet. ${remaining} remaining — no velocity data.`;
      color    = 'red';
    } else {
      const daysNeeded = Math.ceil(remaining / velocity);
      if (daysNeeded <= daysLeft) {
        estimate = `~${daysNeeded} more days at current pace (${velocity.toFixed(2)} stories/day) → on track.`;
        color    = 'green';
      } else if (daysNeeded <= daysLeft + 5) {
        estimate = `~${daysNeeded} days needed, ${daysLeft} remain → tight margin, may slip.`;
        color    = 'orange';
      } else {
        estimate = `~${daysNeeded} days needed but only ${daysLeft} remain → high risk of missing release.`;
        color    = 'red';
      }
    }

    preds.push({
      key:          e.key,
      summary:      e.summary,
      status_type:  e.status_type,
      is_overdue:   e.is_overdue,
      days_active:  e.days_active,
      stories:      e.stories,
      velocity_day: Math.round(velocity * 100) / 100,
      days_left:    daysLeft,
      estimate,
      color,
    });
  }

  return preds;
}

// ─── Month breakdown ──────────────────────────────────────────────────────────

function computeMonthBreakdown(startDate, endDate) {
  const NAMES     = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  const totalDays = Math.round((endDate - startDate) / 86400000);
  const months    = [];
  let cursor      = new Date(startDate);

  while (cursor < endDate) {
    const yr   = cursor.getFullYear();
    const mo   = cursor.getMonth();
    const next = new Date(yr, mo + 1, 1);
    const segEnd = next < endDate ? next : endDate;
    const days   = Math.round((segEnd - cursor) / 86400000);
    months.push({
      label:     `${NAMES[mo]} (${days}d)`,
      days,
      width_pct: days / totalDays * 100,
    });
    cursor = next;
  }

  return months;
}

// ─── Epic sort order ──────────────────────────────────────────────────────────

const STATUS_ORDER = { done: 0, validation: 1, in_progress: 2, not_started: 3 };

function sortEpics(epicData) {
  return epicData.slice().sort((a, b) => {
    const oa = STATUS_ORDER[a.status_type] ?? 4;
    const ob = STATUS_ORDER[b.status_type] ?? 4;
    if (oa !== ob) return oa - ob;
    // Within same status: sort by in_progress_date ascending
    const da = a.in_progress_date || '';
    const db = b.in_progress_date || '';
    return da < db ? -1 : da > db ? 1 : 0;
  });
}

// ─── Main ─────────────────────────────────────────────────────────────────────

async function main() {
  console.log(`\n🚀 Release Progress Report`);
  console.log(`   Team:    ${teamName}`);
  console.log(`   Version: ${versionStr}`);
  console.log(`   Overdue: >${overdueDays} days\n`);

  // 1. Version info
  const { versionInfo, allVersions } = await fetchVersionInfo();
  const releaseStart = new Date(versionInfo.startDate + 'T00:00:00Z');
  const releaseEnd   = new Date(versionInfo.releaseDate + 'T00:00:00Z');
  const today        = new Date();
  today.setUTCHours(0, 0, 0, 0);

  const totalDays    = Math.round((releaseEnd - releaseStart) / 86400000);
  const daysElapsed  = Math.max(0, Math.round((today - releaseStart) / 86400000));
  const daysLeft     = Math.max(0, Math.round((releaseEnd - today) / 86400000));
  const todayPct     = Math.min(100, Math.max(0, Math.round(daysElapsed / totalDays * 100)));

  console.log(`   Dates: ${versionInfo.startDate} → ${versionInfo.releaseDate} (${totalDays} days)`);
  console.log(`   Today: ${today.toISOString().slice(0, 10)} — Day ${daysElapsed}/${totalDays}, ${daysLeft} remaining\n`);

  // 2. Epics + release history in parallel
  console.log('Fetching epics and release history…');
  const [rawEpics, prevHistory] = await Promise.all([
    fetchAllEpics(releaseStart, releaseEnd),
    fetchPrevReleaseHistory(allVersions),
  ]);

  if (rawEpics.length === 0) {
    console.error(`\nNo epics found for team "${teamName}" in version "${versionStr}".`);
    console.error('Check that the version name and team name match exactly as they appear in Jira.');
    process.exit(1);
  }

  // 3. Stories
  console.log('\nFetching stories…');
  const stories = await fetchStoriesForEpics(rawEpics.map(e => e.key));

  // 4. Compute per-epic data
  console.log('\nComputing metrics…');
  const epicDataRaw = rawEpics.map(e =>
    computeEpicData(e, stories, releaseStart, releaseEnd, today, totalDays)
  );
  const epicData = sortEpics(epicDataRaw);

  // 5. Aggregate sections
  const summary     = buildSummary(epicData);
  const alerts      = buildAlerts(epicData, today, releaseEnd);
  const predictions = buildPredictions(epicData, today, releaseEnd);
  const months      = computeMonthBreakdown(releaseStart, releaseEnd);

  // 5b. Assemble release history with pct_change
  const releaseHistory = [
    ...prevHistory,
    { version: versionStr, count: epicData.length },
  ].map((entry, i, arr) => {
    const prev = arr[i - 1];
    const pctChange = (i === 0 || !prev || prev.count === 0)
      ? null
      : Math.round((entry.count - prev.count) / prev.count * 100);
    return { ...entry, pct_change: pctChange };
  });

  // 6. Assemble data payload
  const releaseData = {
    team_name:    teamName,
    version:      versionStr,
    release: {
      name:       versionInfo.name,
      start_date: versionInfo.startDate,
      end_date:   versionInfo.releaseDate,
      released:   versionInfo.released || false,
      total_days: totalDays,
      today_pct:  todayPct,
      months,
    },
    generated_at:      new Date().toISOString(),
    today:             today.toISOString().slice(0, 10),
    days_elapsed:      daysElapsed,
    days_remaining:    daysLeft,
    overdue_threshold: overdueDays,
    summary,
    epics:           epicData,
    alerts,
    predictions,
    release_history: releaseHistory,
  };

  // 7. Render template
  const templatePath = path.join(__dirname, 'template.html');
  if (!fs.existsSync(templatePath)) {
    throw new Error(`template.html not found at ${templatePath}`);
  }
  const template = fs.readFileSync(templatePath, 'utf8');
  const html     = template.replace('{{RELEASE_DATA_JSON}}', JSON.stringify(releaseData, null, 2));

  // 8. Write versioned snapshot
  const dateStr  = today.toISOString().slice(0, 10);
  const teamSlug = teamName.replace(/[^a-zA-Z0-9-]/g, '-').toLowerCase();
  const verSlug  = versionStr.replace(/[^a-zA-Z0-9._-]/g, '_');
  const outDir   = path.join(process.cwd(), 'tmp', 'release-reports', verSlug, dateStr);
  const outFile  = path.join(outDir, `${teamSlug}-release-report.html`);

  fs.mkdirSync(outDir, { recursive: true });
  fs.writeFileSync(outFile, html, 'utf8');

  console.log(`\n✅ Release report generated`);
  console.log(`   Version:  ${versionStr}  |  Team: ${teamName}`);
  console.log(`   Epics:    ${epicData.length} total  (${summary.done} done, ${summary.validation} validation, ${summary.in_progress} in-progress, ${summary.not_started} not-started)`);
  console.log(`   Alerts:   ${alerts.length}  |  Predictions: ${predictions.length}`);
  console.log(`\n📊 Open Report: computer://${outFile}`);
  console.log(`   Path: ${outFile}`);
}

main().catch(err => {
  console.error('\n❌ Fatal:', err.message);
  process.exit(1);
});
