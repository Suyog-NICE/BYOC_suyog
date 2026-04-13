# QA Task Creator - Quick Reference (One Page)

## Syntax
```bash
/qa-task-creator <EPIC-ID> [--assignee "Name"] [--sprint "Sprint"] [--fix-version "Version"] [--dry-run]
```

## Common Commands

| Command | What It Does |
|---------|--------------|
| `/qa-task-creator DE-150962` | Basic: 4 tasks, defaults |
| `/qa-task-creator DE-150962 --assignee "Suyog Kumar"` | Assigned to user |
| `/qa-task-creator DE-150962 --sprint "Sprint 42"` | Added to sprint |
| `/qa-task-creator DE-150962 --fix-version "2024.1"` | Tagged with version |
| `/qa-task-creator DE-150962 --dry-run` | Preview only |
| `/qa-task-creator DE-1 DE-2 DE-3` | Batch: 12 tasks (3 epics) |
| `/qa-task-creator DE-1 --assignee "Name" --sprint "42" --fix-version "2024.1"` | Full config |

## What Gets Created (4 tasks per epic)

1. **[QA] Test case creation for [EPIC]** - Task
2. **[QA] Regression testing for [EPIC]** - Task
3. **[QA] Quality review for [EPIC]** - Task
4. **Test Execution for [EPIC]** - Test Execution (or Task)

**Fields:** Team=DX-Platform-Pune, TaskType=Manual Testing, Priority=P3, Labels=[QA, qa-task, EPIC-KEY]

## Workflows

### Sprint Planning
```bash
# 1. Preview
/qa-task-creator DE-1 DE-2 --assignee "QA Lead" --sprint "42" --dry-run

# 2. Create
/qa-task-creator DE-1 DE-2 --assignee "QA Lead" --sprint "42"
```

### Release Prep
```bash
/qa-task-creator DE-1 DE-2 DE-3 --fix-version "2024.1" --sprint "Release Sprint"
```

### Hotfix
```bash
/qa-task-creator DE-155000 --assignee "Suyog Kumar" --fix-version "2024.1.1-hotfix"
```

## Auto-Resolution

| Parameter | What Happens |
|-----------|--------------|
| `--assignee "Name"` | Searches JIRA → Resolves to account ID |
| `--sprint "Sprint 42"` | Searches active sprints → Resolves to sprint ID |
| `--fix-version "2024.1"` | Used as-is |

**Warnings (non-blocking):**
- User not found → Tasks created unassigned
- Sprint not found → Tasks created without sprint
- Test Execution type unavailable → Falls back to Task

## Tips

✅ **Always dry-run first:** `/qa-task-creator ... --dry-run`  
✅ **Batch 3-10 epics max:** Don't process 50+ at once  
✅ **Use fix version for releases:** `--fix-version "2024.Q1"`  
⚠️ **Sprint must be active:** Closed sprints won't resolve

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Unknown skill" | Restart Claude Code |
| Sprint not found | Use exact name from dry-run output |
| Assignee not found | Check spelling or assign manually |
| Epic not found | Verify ID format (DE-XXXXXX) |

## Examples by Use Case

**Individual Epic:**
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar"
```

**Sprint Batch:**
```bash
/qa-task-creator DE-1 DE-2 DE-3 --sprint "Sprint 42"
```

**Release Batch:**
```bash
/qa-task-creator DE-10 DE-11 DE-12 --fix-version "2024.2"
```

**Full Configuration:**
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

**Preview Mode:**
```bash
/qa-task-creator DE-150962 DE-150963 --assignee "Name" --dry-run
```

---

**Version 2.0** | **DX-Platform-Pune** | **skill:** `qa-task-creator`
