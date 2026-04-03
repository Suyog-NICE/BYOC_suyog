#!/usr/bin/env node
/**
 * Release Progress Report Generator
 *
 * Fetches Jira epics (3 discovery patterns), changelogs, and story counts.
 * Computes Gantt bar positions, overdue flags, and alerts.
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
const overdueDays = parseInt(getArg('--overdue-days') || '30', 10);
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

function epicJql(verName) {
  return `project = ${projectKey} AND issuetype = Epic`
       + ` AND "Target Release[Dropdown]" = "${verName}"`
       + ` AND "Team Name[Dropdown]" = "${teamName}"`
       + ` AND status != Removed`;
}

function epicJiraUrl(verName) {
  return `${JIRA_BASE}/issues/?jql=${encodeURIComponent(epicJql(verName))}`;
}

async function fetchEpicCountForVersion(verName) {
  const epics = await searchJira(epicJql(verName), 'summary,status,customfield_10038');

  const count     = epics.length;
  let   spTotal   = 0;
  let   spPartial = false;
  for (const e of epics) {
    const sp = e.fields.customfield_10038;
    if (sp != null) spTotal += sp;
    else spPartial = true;
  }

  console.log(`    ${verName}: ${count} epics`);
  return { count, story_points: spTotal, sp_partial: spPartial };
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

  const results = await Promise.all(prev.map(v => fetchEpicCountForVersion(v.name)));
  return prev.map((v, i) => ({ version: v.name, ...results[i] }));
}

// ─── Epic discovery ───────────────────────────────────────────────────────────

const EPIC_FIELDS = 'summary,status,assignee,customfield_10038,customfield_10094,customfield_12697';

async function fetchAllEpics() {
  const epics = await searchJira(epicJql(versionStr), EPIC_FIELDS, 'changelog');
  console.log(`  Epics found: ${epics.length}`);
  return epics;
}

// ─── Story fetch ──────────────────────────────────────────────────────────────

async function fetchStoriesForEpics(epicKeys) {
  if (epicKeys.length === 0) return [];
  const keysStr = epicKeys.join(',');
  const fields  = 'summary,status,assignee,issuetype,customfield_10038,customfield_10014,parent';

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

// ─── Sprint replanning analysis ───────────────────────────────────────────────

const IP_WEEK_DAYS    = 7;
const SPRINT_DAYS     = 21;
const SPRINTS_BUFFER  = 2; // flag changes after this many sprints

function computeSprintCutoff(releaseStart) {
  const days = IP_WEEK_DAYS + SPRINT_DAYS * SPRINTS_BUFFER;
  return new Date(releaseStart.getTime() + days * 86400000);
}

function extractSprintChanges(epic, cutoffDate) {
  const histories = (epic.changelog && epic.changelog.histories) || [];
  const changes = [];
  for (const h of histories) {
    const item = h.items.find(i => i.field === 'Target Sprint');
    if (!item) continue;
    const date = new Date(h.created);
    if (date > cutoffDate) {
      changes.push({
        date: date.toISOString().slice(0, 10),
        from: item.fromString || null,
        to:   item.toString  || null,
      });
    }
  }
  return changes.sort((a, b) => a.date.localeCompare(b.date));
}

// ─── Release schedule: fetched at runtime from Confluence PMO page ────────────

const CONFLUENCE_PMO_PAGE_ID = '15103062';

/** Convert PMO date string like "7-Jan-26" → "2026-01-07" */
function parsePmoDate(str) {
  const MONTHS = {
    Jan:'01', Feb:'02', Mar:'03', Apr:'04', May:'05', Jun:'06',
    Jul:'07', Aug:'08', Sep:'09', Oct:'10', Nov:'11', Dec:'12',
  };
  const m = str.trim().match(/^(\d{1,2})-([A-Za-z]{3})-(\d{2})$/);
  if (!m) return null;
  return `20${m[3]}-${MONTHS[m[2]] || '00'}-${m[1].padStart(2, '0')}`;
}

/**
 * Fetch the Release PMO Confluence page and extract the IP week end date
 * and sprint schedule for the requested release version.
 * Returns { ipWeekEnd: 'YYYY-MM-DD' | null, sprints: [{name, start, end}] }
 */
async function fetchReleaseSchedule(versionStr) {
  const url = `${JIRA_BASE}/wiki/rest/api/content/${CONFLUENCE_PMO_PAGE_ID}?expand=body.view`;
  let data;
  try {
    data = await httpsGet(url);
  } catch (e) {
    console.warn(`  ⚠ Could not fetch Confluence PMO page: ${e.message}`);
    return { ipWeekEnd: null, sprints: [] };
  }

  const html = ((data.body || {}).view || {}).value || '';
  const stripTags = s =>
    s.replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim();

  // Parse all table rows into arrays of cell text
  const rows = [];
  const rowRe = /<tr[^>]*>([\s\S]*?)<\/tr>/gi;
  let rowMatch;
  while ((rowMatch = rowRe.exec(html)) !== null) {
    const cells = [];
    const cellRe = /<t[dh][^>]*>([\s\S]*?)<\/t[dh]>/gi;
    let cellMatch;
    while ((cellMatch = cellRe.exec(rowMatch[1])) !== null) cells.push(stripTags(cellMatch[1]));
    if (cells.length >= 5) rows.push(cells);
  }

  // Walk rows: find IP week row for the version, then collect sprint rows that follow
  // Expected columns (0-based): 0=start, 1=end, 2=sprint#, 3=targetRelease, 4=sprintName
  let ipWeekEnd = null;
  const sprints = [];
  let capturing = false;

  for (const cells of rows) {
    const [startCell, endCell, sprintNumCell, targetRelCell, sprintNameCell] = cells;
    const sprintNameUpper = (sprintNameCell || '').toUpperCase();
    const targetRel = targetRelCell || '';

    if (targetRel.includes(versionStr) && sprintNameUpper.includes('IP')) {
      // This is the IP week row for our version
      ipWeekEnd = parsePmoDate(endCell);
      capturing = true;
      continue;
    }

    if (!capturing) continue;

    // Stop if we hit an IP row for a different version
    if (sprintNameUpper.includes('IP') && !targetRel.includes(versionStr)) break;

    // Collect numbered sprint rows
    if (/^\d+$/.test((sprintNumCell || '').trim())) {
      const s = parsePmoDate(startCell);
      const e = parsePmoDate(endCell);
      if (s && e) {
        // Use the sprint name up to any trailing " Jira..." link text
        const name = (sprintNameCell || '').split(/\s+Jira/)[0].trim();
        sprints.push({ name, start: s, end: e });
      }
    }
  }

  if (!ipWeekEnd) {
    console.warn(`  ⚠ Could not find IP week for version ${versionStr} in Confluence PMO page`);
  }
  console.log(`   Release schedule fetched from Confluence: IP week ends ${ipWeekEnd || 'unknown'}, ${sprints.length} sprint(s) found`);
  return { ipWeekEnd, sprints };
}

function buildScopeCreep(rawEpics, versionStr, ipWeekEnd) {
  const ipEndStr = ipWeekEnd;
  if (!ipEndStr) return { items: [], ip_week_end: null };

  const ipEndDate = new Date(ipEndStr + 'T23:59:59Z');
  const result = [];

  for (const epic of rawEpics) {
    const histories = (epic.changelog && epic.changelog.histories) || [];
    // Find the first changelog entry where Target Release (or Fix Version) was set to this version
    const firstSet = histories
      .filter(h => h.items.some(i =>
        i.field === 'Target Release' &&
        (i.toString || '').includes(versionStr)
      ))
      .sort((a, b) => new Date(a.created) - new Date(b.created))[0];

    if (!firstSet) continue; // never recorded in changelog — was set at creation or before range
    const setDate = new Date(firstSet.created);
    if (setDate <= ipEndDate) continue; // set during or before IP week — planned

    result.push({
      key:      epic.key,
      summary:  epic.fields.summary,
      assignee: epic.fields.assignee ? epic.fields.assignee.displayName : 'Unassigned',
      jira_url: `${JIRA_BASE}/browse/${epic.key}`,
      added_date: firstSet.created.slice(0, 10),
      commitment_type: (epic.fields.customfield_10094 || {}).value || null,
    });
  }

  return { items: result, ip_week_end: ipEndStr };
}

function buildSprintProgression(epicData, sprints, today) {
  if (!sprints || sprints.length === 0) return null;

  const total = epicData.length;
  if (total === 0) return null;

  // Precompute done timestamps once instead of inside each sprint iteration
  const todayTime  = today.getTime();
  const doneTimes  = epicData
    .filter(e => e.done_date)
    .map(e => new Date(e.done_date + 'T23:59:59Z').getTime());

  return sprints.map(sprint => {
    const sprintEndTime = new Date(sprint.end + 'T23:59:59Z').getTime();
    const isPast        = sprintEndTime <= todayTime;
    const doneByEnd     = doneTimes.filter(t => t <= sprintEndTime).length;
    const pct = Math.round((doneByEnd / total) * 100);
    return {
      name:      sprint.name,
      end:       sprint.end,
      done:      doneByEnd,
      total,
      pct,
      is_past:   isPast,
    };
  });
}

function buildCommitmentDeviations(rawEpics) {
  const result = [];
  for (const epic of rawEpics) {
    const histories = (epic.changelog && epic.changelog.histories) || [];
    const changes = histories
      .filter(h => h.items.some(i => i.field === 'Commitment Type'))
      .sort((a, b) => new Date(a.created) - new Date(b.created));
    if (changes.length === 0) continue;
    const firstChange = changes[0].items.find(i => i.field === 'Commitment Type');
    const lastChange  = changes[changes.length - 1].items.find(i => i.field === 'Commitment Type');
    const originalType = firstChange.fromString || null;
    if (!originalType || originalType.toLowerCase() !== 'committed') continue;
    result.push({
      key:         epic.key,
      summary:     epic.fields.summary,
      assignee:    epic.fields.assignee ? epic.fields.assignee.displayName : 'Unassigned',
      jira_url:    `${JIRA_BASE}/browse/${epic.key}`,
      ct_original: originalType,
      ct_current:  (epic.fields.customfield_10094 || {}).value || lastChange.toString || null,
      ct_changed:  changes[changes.length - 1].created.slice(0, 10),
    });
  }
  return result;
}

function buildReplanning(rawEpics, cutoffDate) {
  const result = [];
  for (const epic of rawEpics) {
    const changes = extractSprintChanges(epic, cutoffDate);
    if (changes.length === 0) continue;
    result.push({
      key:      epic.key,
      summary:  epic.fields.summary,
      assignee: epic.fields.assignee ? epic.fields.assignee.displayName : 'Unassigned',
      jira_url: `${JIRA_BASE}/browse/${epic.key}`,
      changes,
    });
  }
  return result;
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

function computeEpicData(epic, allStories, releaseStart, releaseEnd, today, totalDays, cutoffDate) {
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

  // Days spent in each phase
  const ipEnd = dates.validationDate || dates.doneDate || today;
  const daysInProgress = dates.inProgressDate
    ? Math.round((ipEnd - dates.inProgressDate) / 86400000)
    : null;
  const daysInValidation = dates.validationDate
    ? Math.round(((dates.doneDate || today) - dates.validationDate) / 86400000)
    : null;

  // Flag: epic is "New" but stories are actively being worked
  const hasStoryActivity = epicStatus === 'not_started'
    && (storyStats.in_progress + storyStats.done + storyStats.validation) > 0;

  // Target Sprint: current value from field; original from changelog (first fromString)
  const targetSprintCurrent  = (epic.fields.customfield_12697 || {}).value || null;
  const allSprintChanges     = (epic.changelog && epic.changelog.histories || [])
    .filter(h => h.items.some(i => i.field === 'Target Sprint'))
    .sort((a, b) => new Date(a.created) - new Date(b.created));
  const targetSprintOriginal = allSprintChanges.length > 0
    ? (allSprintChanges[0].items.find(i => i.field === 'Target Sprint').fromString || targetSprintCurrent)
    : targetSprintCurrent;
  const sprintDeviated = cutoffDate
    ? allSprintChanges.some(h => new Date(h.created) > cutoffDate)
    : false;

  return {
    key:                   epic.key,
    summary:               epic.fields.summary,
    assignee:              epic.fields.assignee ? epic.fields.assignee.displayName : 'Unassigned',
    status:                epic.fields.status.name,
    status_type:           epicStatus,
    in_progress_date:      dates.inProgressDate ? dates.inProgressDate.toISOString().slice(0, 10) : null,
    validation_date:       dates.validationDate  ? dates.validationDate.toISOString().slice(0, 10)  : null,
    done_date:             dates.doneDate        ? dates.doneDate.toISOString().slice(0, 10)        : null,
    days_active:           daysActive,
    days_in_progress:      daysInProgress,
    days_in_validation:    daysInValidation,
    commitment_type:       (epic.fields.customfield_10094 || {}).value || null,
    target_sprint:         targetSprintCurrent,
    target_sprint_original: targetSprintOriginal,
    sprint_deviated:       sprintDeviated,
    is_overdue:            gantt.is_overdue,
    has_story_activity:    hasStoryActivity,
    jira_url:              `${JIRA_BASE}/browse/${epic.key}`,
    stories:               storyStats,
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

// ─── Bug fetch & summary ──────────────────────────────────────────────────────

const BUG_FIELDS = 'summary,status,assignee,customfield_10055,created,resolutiondate'; // customfield_10055 = Regression

async function fetchBugs() {
  const jql = `project = ${projectKey} AND issuetype = Bug`
            + ` AND fixVersion = "${versionStr}"`
            + ` AND "Team Name[Dropdown]" = "${teamName}"`;
  const bugs = await searchJira(jql, BUG_FIELDS);
  console.log(`  Bugs (fix version + team): ${bugs.length}`);
  return bugs;
}

function buildBugList(bugs, today) {
  return bugs.map(b => {
    const createdDate    = b.fields.created ? new Date(b.fields.created) : null;
    const resolvedDate   = b.fields.resolutiondate ? new Date(b.fields.resolutiondate) : null;
    const statusType     = classifyStatus(b.fields.status.name);
    let totalDays        = null;
    if (createdDate) {
      const endDate = resolvedDate || (statusType === 'in_progress' ? today : null);
      if (endDate) totalDays = Math.max(1, Math.round((endDate - createdDate) / 86400000));
    }
    return {
      key:         b.key,
      summary:     b.fields.summary,
      status:      b.fields.status.name,
      status_type: classifyStatus(b.fields.status.name),
      assignee:    b.fields.assignee ? b.fields.assignee.displayName : 'Unassigned',
      regression:  (b.fields.customfield_10055 || {}).value === 'Yes',
      jira_url:    `${JIRA_BASE}/browse/${b.key}`,
      created_date:  createdDate ? createdDate.toISOString().slice(0, 10) : null,
      total_days:    totalDays,
      days_ongoing:  totalDays != null && !resolvedDate,
    };
  });
}

// Accepts the processed bug list from buildBugList (not raw Jira issues)
function buildBugSummaries(bugList) {
  const regression     = { total: 0, done: 0, validation: 0, in_progress: 0, not_started: 0 };
  const non_regression = { total: 0, done: 0, validation: 0, in_progress: 0, not_started: 0 };

  for (const b of bugList) {
    const bucket = b.regression ? regression : non_regression;
    bucket.total++;
    bucket[b.status_type]++;
  }

  return { regression, non_regression };
}

// ─── Alerts ───────────────────────────────────────────────────────────────────

function buildAlerts(epicData, today, releaseEnd) {
  const daysLeft = Math.max(0, Math.round((releaseEnd - today) / 86400000));
  const alerts   = [];

  for (const e of epicData) {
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

  // 2. Epics + release history + bugs in parallel
  console.log('Fetching epics, release history, and bugs…');
  const [rawEpics, prevHistory, bugs] = await Promise.all([
    fetchAllEpics(),
    fetchPrevReleaseHistory(allVersions),
    fetchBugs(),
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
  const sprintCutoff = computeSprintCutoff(releaseStart);
  console.log(`   Sprint cutoff (after first ${SPRINTS_BUFFER} sprints): ${sprintCutoff.toISOString().slice(0, 10)}`);

  const epicDataRaw = rawEpics.map(e =>
    computeEpicData(e, stories, releaseStart, releaseEnd, today, totalDays, sprintCutoff)
  );
  const epicData = sortEpics(epicDataRaw);

  // 5. Aggregate sections
  const summary      = buildSummary(epicData);
  const bugList      = buildBugList(bugs, today);
  const bugSummaries = buildBugSummaries(bugList);
  const alerts       = buildAlerts(epicData, today, releaseEnd);
  const replanning            = buildReplanning(rawEpics, sprintCutoff);
  console.log(`   Mid-release replanning: ${replanning.length} epic(s) with sprint changes after cutoff`);
  const commitmentDeviations  = buildCommitmentDeviations(rawEpics);
  console.log(`   Commitment deviations: ${commitmentDeviations.length} epic(s) with commitment type changes`);
  const releaseSchedule       = await fetchReleaseSchedule(versionStr);
  const scopeCreep            = buildScopeCreep(rawEpics, versionStr, releaseSchedule.ipWeekEnd);
  console.log(`   Scope creep: ${scopeCreep.items.length} epic(s) added after IP week (${scopeCreep.ip_week_end || 'unknown'})`);
  const sprintProgression     = buildSprintProgression(epicData, releaseSchedule.sprints, today);
  const months      = computeMonthBreakdown(releaseStart, releaseEnd);

  // 5b. Assemble release history with pct_change (based on story points)
  let curSP = 0, curSPPartial = false;
  for (const e of rawEpics) {
    const sp = e.fields.customfield_10038;
    if (sp != null) curSP += sp;
    else curSPPartial = true;
  }

  const releaseHistory = [
    ...prevHistory,
    { version: versionStr, count: epicData.length, story_points: curSP, sp_partial: curSPPartial,
      jira_url: epicJiraUrl(versionStr) },
  ].map((entry, i, arr) => {
    if (!entry.jira_url) entry.jira_url = epicJiraUrl(entry.version);
    const prev = arr[i - 1];
    const pctChange = (i === 0 || !prev || prev.story_points === 0)
      ? null
      : Math.round((entry.story_points - prev.story_points) / prev.story_points * 100);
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
    bug_regression:     bugSummaries.regression,
    bug_non_regression: bugSummaries.non_regression,
    bug_list:           bugList,
    epics:           epicData,
    alerts,
    release_history: releaseHistory,
    replanning,
    commitment_deviations: commitmentDeviations,
    scope_creep:         scopeCreep,
    sprint_progression:  sprintProgression,
    sprint_cutoff:       sprintCutoff.toISOString().slice(0, 10),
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
  console.log(`   Alerts:   ${alerts.length}`);
  console.log(`\n📊 Open Report: computer://${outFile}`);
  console.log(`   Path: ${outFile}`);
}

main().catch(err => {
  console.error('\n❌ Fatal:', err.message);
  process.exit(1);
});
