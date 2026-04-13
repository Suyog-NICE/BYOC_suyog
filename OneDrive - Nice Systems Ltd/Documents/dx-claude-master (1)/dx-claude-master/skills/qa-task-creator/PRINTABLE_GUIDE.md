# QA Task Creator - Printable Guide

**Skill:** `/qa-task-creator`  
**Version:** 2.0  
**Team:** DX-Platform-Pune  
**Created by:** Suyog Kumar

---

## Command Syntax

```
/qa-task-creator <EPIC-ID> [--assignee "Name"] [--sprint "Sprint"] [--fix-version "Version"] [--dry-run]
```

---

## Top 10 Most Used Commands

| # | Command | Use Case |
|---|---------|----------|
| 1 | `/qa-task-creator DE-150962` | Basic: Create 4 tasks |
| 2 | `/qa-task-creator DE-150962 --dry-run` | Preview before creating |
| 3 | `/qa-task-creator DE-150962 --assignee "Suyog Kumar"` | Assign to someone |
| 4 | `/qa-task-creator DE-150962 --sprint "Sprint 42"` | Add to sprint |
| 5 | `/qa-task-creator DE-150962 --fix-version "2024.1"` | Tag with version |
| 6 | `/qa-task-creator DE-1 DE-2 DE-3` | Batch: 3 epics (12 tasks) |
| 7 | `/qa-task-creator DE-1 --assignee "Name" --sprint "42"` | Assign + Sprint |
| 8 | `/qa-task-creator DE-1 --assignee "Name" --sprint "42" --fix-version "2024.1"` | Full config |
| 9 | `/qa-task-creator DE-1 DE-2 --sprint "42" --dry-run` | Batch preview |
| 10 | `/qa-task-creator DE-1 DE-2 --fix-version "2024.1"` | Release batch |

---

## What Gets Created (4 Tasks per Epic)

| # | Task | Type | Purpose |
|---|------|------|---------|
| 1 | [QA] Test case creation | Task | Create test cases |
| 2 | [QA] Regression testing | Task | Run regression tests |
| 3 | [QA] Quality review | Task | Review quality |
| 4 | Test Execution | Test Execution* | Execute tests |

*Falls back to Task if Test Execution type unavailable

**All tasks include:**
- Team: DX-Platform-Pune
- Task Type: Manual Testing
- Priority: P3
- Epic Link: <EPIC-KEY>
- Labels: QA, qa-task, <EPIC-KEY>

---

## Workflows

### Sprint Planning Workflow
```
1. /qa-task-creator DE-1 DE-2 DE-3 --assignee "QA Lead" --sprint "42" --dry-run
   → Preview tasks

2. /qa-task-creator DE-1 DE-2 DE-3 --assignee "QA Lead" --sprint "42"
   → Create tasks
```

### Release Workflow
```
1. /qa-task-creator DE-10 DE-11 DE-12 --fix-version "2024.2" --dry-run
   → Preview

2. /qa-task-creator DE-10 DE-11 DE-12 --fix-version "2024.2" --sprint "Release"
   → Create
```

### Hotfix Workflow
```
/qa-task-creator DE-155000 --assignee "Suyog Kumar" --fix-version "2024.1.1-hotfix"
```

---

## Auto-Resolution

| Parameter | Input | Resolves To | Example |
|-----------|-------|-------------|---------|
| `--assignee` | Display name | Account ID | "Suyog Kumar" → 712020:bc... |
| `--sprint` | Sprint name | Sprint ID | "Sprint 42" → 10646 |
| `--fix-version` | Version | Used as-is | "2024.1" → "2024.1" |

**If resolution fails:**
- Assignee not found → Tasks created unassigned
- Sprint not found → Tasks created without sprint
- **Execution continues** (graceful degradation)

---

## Common Warnings

| Warning | Meaning | Action |
|---------|---------|--------|
| ⚠️ Sprint "Sprint 42" not found | Sprint doesn't exist or isn't active | Use active sprint or assign manually |
| ⚠️ User "Name" not found | User doesn't exist in JIRA | Check spelling or assign manually |
| ℹ️ Test Execution type unavailable | Issue type not in project | Automatically uses Task type |

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Unknown skill" | Restart Claude Code |
| Sprint not resolving | Use exact name from dry-run output |
| Assignee not resolving | Check spelling in JIRA |
| Epic not found | Verify ID format: DE-XXXXXX |

---

## Pro Tips

✅ **Always dry-run first** for new combinations  
✅ **Batch 3-10 epics** at a time  
✅ **Use fix version** for release tracking  
⚠️ **Sprint must be active** (not closed)  

---

## Quick Examples

**Individual Epic (Assigned)**
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar"
```

**Sprint Batch (3 Epics)**
```bash
/qa-task-creator DE-1 DE-2 DE-3 --sprint "Sprint 42"
```

**Release Batch (Tagged)**
```bash
/qa-task-creator DE-10 DE-11 DE-12 --fix-version "2024.2"
```

**Full Configuration**
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

**Preview Mode**
```bash
/qa-task-creator DE-150962 --assignee "Name" --sprint "42" --dry-run
```

---

## Decision Tree

```
Need QA tasks? → /qa-task-creator DE-XXXXX
   │
   ├─ Assign to someone? → Add --assignee "Name"
   │
   ├─ Add to sprint? → Add --sprint "Sprint Name"
   │
   ├─ Tag with version? → Add --fix-version "Version"
   │
   ├─ Multiple epics? → Add more epic IDs
   │
   └─ Preview first? → Add --dry-run
```

---

## Field Reference

**Custom Fields:**
- `customfield_10098` = Team Name: "DX-Platform-Pune"
- `customfield_10286` = Task Type: "Manual Testing"
- `customfield_10014` = Epic Link
- `customfield_10020` = Sprint (requires ID)

**System Fields:**
- `assignee` = Requires account ID
- `fixVersions` = Array of version objects
- `priority` = "P3"

---

## Related Documentation

- **SKILL.md** - Complete instructions (248 lines)
- **CHEAT_SHEET.md** - All commands (452 lines)
- **REFERENCE.md** - Detailed specs (672 lines)
- **WORKFLOW_DIAGRAM.md** - Visual guides (400 lines)

---

## Quick Reference Card

```
┌──────────────────────────────────────────────┐
│         QA TASK CREATOR v2.0                 │
├──────────────────────────────────────────────┤
│ BASIC: /qa-task-creator DE-XXXXX            │
│                                              │
│ OPTIONS:                                     │
│   --assignee "Name"    Auto-resolves to ID  │
│   --sprint "Sprint"    Auto-resolves to ID  │
│   --fix-version "Ver"  Applied as-is        │
│   --dry-run            Preview only         │
│                                              │
│ BATCH: Add multiple epic IDs                │
│                                              │
│ CREATES: 4 tasks per epic                   │
│   1. Test case creation                     │
│   2. Regression testing                     │
│   3. Quality review                         │
│   4. Test Execution                         │
│                                              │
│ TEAM: DX-Platform-Pune                      │
│ PRIORITY: P3                                │
│ TYPE: Manual Testing                        │
└──────────────────────────────────────────────┘
```

---

**Print this page for quick daily reference!**

---

*Last Updated: 2026-04-13 | Version 2.0*
