# QA Task Creator - Command Cheat Sheet

> **Quick Reference Guide for `/qa-task-creator` skill**  
> Creates 4 standard QA tasks per epic: Test Case Creation, Regression Testing, Quality Review, Test Execution

---

## 🚀 Quick Start

### Basic Syntax
```bash
/qa-task-creator <EPIC-ID> [OPTIONS]
```

### Available Options
| Flag | Description | Example |
|------|-------------|---------|
| `--assignee "Name"` | Assign tasks to user (auto-resolves to account ID) | `--assignee "Suyog Kumar"` |
| `--sprint "Name"` | Add tasks to sprint (auto-resolves to sprint ID) | `--sprint "Sprint 42"` |
| `--fix-version "Version"` | Set fix version | `--fix-version "2024.1"` |
| `--dry-run` | Preview without creating | `--dry-run` |

---

## 📚 Command Examples

### Basic Commands

#### 1. Simplest Usage
```bash
/qa-task-creator DE-150962
```
Creates 4 tasks with defaults (unassigned, no sprint, no version)

#### 2. With Full URL
```bash
/qa-task-creator https://nice-ce-cxone-prod.atlassian.net/browse/DE-150962
```
Accepts JIRA URL instead of just ID

---

### Single Epic + Options

#### 3. Assignee Only
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar"
```

#### 4. Sprint Only
```bash
/qa-task-creator DE-150962 --sprint "Sprint 42"
```

#### 5. Fix Version Only
```bash
/qa-task-creator DE-150962 --fix-version "2024.1"
```

#### 6. Assignee + Sprint
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42"
```

#### 7. All Options (Full Configuration)
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

---

### Batch Processing (Multiple Epics)

#### 8. Basic Batch
```bash
/qa-task-creator DE-150962 DE-150963 DE-150964
```
Creates 12 tasks (4 per epic)

#### 9. Batch with Assignee
```bash
/qa-task-creator DE-150962 DE-150963 --assignee "Suyog Kumar"
```

#### 10. Batch with All Options
```bash
/qa-task-creator DE-150962 DE-150963 DE-150964 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

---

### Dry Run (Preview Mode)

#### 11. Basic Dry Run
```bash
/qa-task-creator DE-150962 --dry-run
```
Preview only, no tasks created

#### 12. Full Dry Run
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1" --dry-run
```
Test all parameter resolution before creating

#### 13. Batch Dry Run
```bash
/qa-task-creator DE-150962 DE-150963 --dry-run
```
Preview multiple epics

---

## 🎯 Real-World Scenarios

### Sprint Planning
```bash
# Step 1: Preview tasks for all sprint epics
/qa-task-creator DE-150962 DE-150963 DE-150964 --assignee "Suyog Kumar" --sprint "Sprint 42" --dry-run

# Step 2: Create tasks
/qa-task-creator DE-150962 DE-150963 DE-150964 --assignee "Suyog Kumar" --sprint "Sprint 42"
```

### Release Preparation
```bash
# Create QA tasks for all epics in release
/qa-task-creator DE-151001 DE-151002 DE-151003 --fix-version "2024.2.0" --sprint "Release Sprint"
```

### Hotfix QA Tasks
```bash
# Quick QA tasks for hotfix (no sprint)
/qa-task-creator DE-155000 --assignee "Suyog Kumar" --fix-version "2024.1.1-hotfix"
```

### Backlog Tasks (Unassigned)
```bash
# Create tasks for team to pick up
/qa-task-creator DE-150962 DE-150963 --sprint "Sprint 42"
```

### New Team Member Validation
```bash
# Test if new team member exists in JIRA
/qa-task-creator DE-150962 --assignee "New Team Member" --dry-run
```

---

## 💡 Pro Tips

### ✅ Best Practices

1. **Always dry-run first for new combinations**
   ```bash
   /qa-task-creator DE-150962 --assignee "New Person" --dry-run
   ```

2. **Batch epics by sprint**
   ```bash
   /qa-task-creator DE-1 DE-2 DE-3 --sprint "Sprint 42"
   ```

3. **Keep batches reasonable (3-10 epics)**
   ```bash
   /qa-task-creator DE-1 DE-2 DE-3 DE-4 DE-5  # Good
   # Don't process 50+ epics at once - split into batches
   ```

4. **Use fix version for release tracking**
   ```bash
   /qa-task-creator DE-1 DE-2 --fix-version "2024.Q2"
   ```

### ⚡ Workflow Patterns

**Pattern 1: Sprint Planning**
```bash
1. /qa-task-creator <EPICS> --dry-run                    # Preview
2. /qa-task-creator <EPICS> --assignee "QA Lead" --sprint "N"  # Create
```

**Pattern 2: Release Workflow**
```bash
1. /qa-task-creator <EPICS> --fix-version "X.Y" --dry-run    # Preview
2. /qa-task-creator <EPICS> --fix-version "X.Y" --sprint "N"  # Create
```

**Pattern 3: Quick Individual Epic**
```bash
1. /qa-task-creator DE-XXXXX --dry-run            # Quick check
2. /qa-task-creator DE-XXXXX --assignee "Name"    # Create & assign
```

---

## 🔧 Parameter Formats

### Assignee Formats
```bash
# Standard name
--assignee "John Doe"

# Name with middle initial
--assignee "John A. Doe"

# Name with special characters
--assignee "O'Brien, Mike"
```

### Sprint Formats
```bash
# Standard sprint name
--sprint "Sprint 42"

# Sprint with year
--sprint "Sprint 2024.1"

# Custom sprint name
--sprint "Release Sprint - March"

# Sprint with special characters
--sprint "Q1-Sprint-2024"
```

### Version Formats
```bash
# Semantic versioning
--fix-version "2024.1.0"

# Year-based
--fix-version "2024.Q1"

# Release name
--fix-version "Spring Release"

# Short version
--fix-version "v1.5"
```

---

## 📊 What Gets Created

### Tasks Created (4 per epic)

1. **[QA] Test case creation for [EPIC-KEY]**
   - Issue Type: Task
   - Purpose: Create comprehensive test cases
   - Includes: Epic context, acceptance criteria, related stories

2. **[QA] Regression testing for [EPIC-KEY]**
   - Issue Type: Task
   - Purpose: Execute regression test suite
   - Includes: Test scope, affected areas

3. **[QA] Quality review for [EPIC-KEY]**
   - Issue Type: Task
   - Purpose: Conduct quality review
   - Includes: Code quality, test coverage, documentation

4. **Test Execution for [EPIC-KEY]**
   - Issue Type: Test Execution (fallback to Task)
   - Purpose: Execute all test cases
   - Includes: Test plan, defect management, reporting

### Field Configuration

**Hardcoded Fields:**
- Team: `DX-Platform-Pune`
- Task Type: `Manual Testing`
- Priority: `P3`
- Labels: `["QA", "qa-task", "<EPIC-KEY>"]`

**Dynamic Fields:**
- Epic Link: From epic ID
- Assignee: From `--assignee` (auto-resolved)
- Sprint: From `--sprint` (auto-resolved)
- Fix Version: From `--fix-version`

---

## ⚠️ Common Warnings

### Sprint Not Found
```
⚠️ Sprint "Sprint 42" not found in active sprints.
Tasks will be created WITHOUT sprint assignment.
```
**Solution:** Use an active sprint name or assign manually after creation

### Assignee Not Found
```
⚠️ User "Name" not found in JIRA.
Tasks will be created as unassigned.
```
**Solution:** Check spelling or assign manually after creation

### Test Execution Type Fallback
```
ℹ️ 'Test Execution' issue type not available.
Created as 'Task' issue type instead.
```
**Note:** This is expected and handled automatically

---

## 🐛 Troubleshooting

### Problem: "Unknown skill: qa-task-creator"
**Solution:** Restart Claude Code to load the new skill

### Problem: Sprint not resolving
**Check:**
1. Is sprint active? (not closed/completed)
2. Is spelling exact? (case-sensitive)
3. Is sprint in project DE?

**Fix:**
```bash
# List active sprints first
/qa-task-creator DE-150962 --dry-run  # Check output for active sprints

# Use exact sprint name from list
/qa-task-creator DE-150962 --sprint "CX.26.3.IP (08Apr26)"
```

### Problem: Assignee not resolving
**Check:**
1. Is user in JIRA?
2. Is spelling correct?
3. Does user have access to project?

**Fix:**
```bash
# Test with dry-run first
/qa-task-creator DE-150962 --assignee "Exact Name" --dry-run
```

### Problem: Epic not found
**Check:**
1. Epic ID format correct? (DE-XXXXXX)
2. Does epic exist?
3. Do you have permission to view?

**Fix:**
```bash
# Try with full URL
/qa-task-creator https://nice-ce-cxone-prod.atlassian.net/browse/DE-150962
```

---

## 📖 Quick Reference Card

```
┌─────────────────────────────────────────────────────────────┐
│              QA TASK CREATOR QUICK REFERENCE                │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  BASIC:                                                     │
│    /qa-task-creator <EPIC-ID>                              │
│                                                             │
│  WITH OPTIONS:                                              │
│    /qa-task-creator <EPIC-ID> \                            │
│      --assignee "Name" \                                   │
│      --sprint "Sprint Name" \                              │
│      --fix-version "Version"                               │
│                                                             │
│  BATCH:                                                     │
│    /qa-task-creator <EPIC1> <EPIC2> <EPIC3> [OPTIONS]     │
│                                                             │
│  DRY RUN:                                                   │
│    /qa-task-creator <EPIC-ID> [OPTIONS] --dry-run         │
│                                                             │
│  CREATES:                                                   │
│    ✓ [QA] Test case creation                              │
│    ✓ [QA] Regression testing                              │
│    ✓ [QA] Quality review                                  │
│    ✓ Test Execution                                       │
│                                                             │
│  TEAM: DX-Platform-Pune                                     │
│  PRIORITY: P3                                               │
│  TASK TYPE: Manual Testing                                  │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 🔗 Related Documentation

- **SKILL.md** - Complete skill instructions (248 lines, ~1,700 tokens)
- **REFERENCE.md** - Detailed templates, field mappings, troubleshooting
- **jira-test-case-generator** - Create detailed test case scenarios

---

## 📝 Example Session

```bash
# Morning: Plan QA work for sprint

# 1. Check what would be created
$ /qa-task-creator DE-150962 DE-150963 --assignee "Suyog Kumar" --sprint "Sprint 42" --dry-run

# Output:
# ✓ Epic DE-150962 found
# ✓ Epic DE-150963 found
# ✓ Assignee resolved: Suyog Kumar (712020:bc89...)
# ⚠️ Sprint "Sprint 42" not found
# 
# Will create 8 tasks (4 per epic)
# DRY RUN - No tasks created

# 2. Update with active sprint
$ /qa-task-creator DE-150962 DE-150963 --assignee "Suyog Kumar" --sprint "CX.26.3.IP (08Apr26)" --fix-version "2024.1"

# Output:
# ✅ Created 8 tasks across 2 epics
# All tasks assigned to Suyog Kumar
# All tasks in sprint CX.26.3.IP (08Apr26)
# All tasks tagged with fix version 2024.1

# Done! ✨
```

---

## 📊 Command Categories Summary

| Category | Count | Page Reference |
|----------|-------|----------------|
| Basic Commands | 2 | Examples #1-2 |
| Single Epic + Options | 5 | Examples #3-7 |
| Batch Processing | 3 | Examples #8-10 |
| Dry Run | 3 | Examples #11-13 |
| Real-World Scenarios | 5 | Section: Real-World |
| Parameter Formats | 9 | Section: Parameter Formats |
| **Total Examples** | **27+** | |

---

**Version:** 2.0  
**Last Updated:** 2026-04-13  
**Created by:** Suyog Kumar, DX-Platform-Pune  
**Skill Location:** `skills/qa-task-creator/`

---

*💡 Tip: Print this cheat sheet and keep it handy for daily QA task creation!*
