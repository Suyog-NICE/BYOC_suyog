# QA Task Creator - Workflow Diagram

## Visual Decision Tree

```
┌─────────────────────────────────────────────────────────────────┐
│         START: Need QA Tasks for Epic(s)                        │
└───────────────────────────────┬─────────────────────────────────┘
                                │
                                ▼
                    ┌───────────────────────┐
                    │  How many epics?      │
                    └───────┬───────────────┘
                            │
                ┌───────────┴───────────┐
                │                       │
                ▼                       ▼
    ┌──────────────────┐    ┌──────────────────┐
    │  Single Epic     │    │  Multiple Epics  │
    │  DE-150962       │    │  DE-1 DE-2 DE-3  │
    └────────┬─────────┘    └────────┬─────────┘
             │                       │
             └───────────┬───────────┘
                         │
                         ▼
            ┌────────────────────────┐
            │  Need assignee?        │
            └────────┬───────────────┘
                     │
         ┌───────────┴───────────┐
         │                       │
         ▼                       ▼
    ┌─────────┐            ┌─────────┐
    │   YES   │            │   NO    │
    └────┬────┘            └────┬────┘
         │                      │
         │  --assignee "Name"   │ (skip)
         │                      │
         └──────────┬───────────┘
                    │
                    ▼
       ┌────────────────────────┐
       │  Need sprint?          │
       └────────┬───────────────┘
                │
    ┌───────────┴───────────┐
    │                       │
    ▼                       ▼
┌─────────┐            ┌─────────┐
│   YES   │            │   NO    │
└────┬────┘            └────┬────┘
     │                      │
     │  --sprint "Sprint"   │ (skip)
     │                      │
     └──────────┬───────────┘
                │
                ▼
   ┌────────────────────────┐
   │  Need fix version?     │
   └────────┬───────────────┘
            │
┌───────────┴───────────┐
│                       │
▼                       ▼
┌─────────┐        ┌─────────┐
│   YES   │        │   NO    │
└────┬────┘        └────┬────┘
     │                  │
     │  --fix-version   │ (skip)
     │                  │
     └──────┬───────────┘
            │
            ▼
┌───────────────────────────┐
│  Want to preview first?   │
└───────────┬───────────────┘
            │
┌───────────┴───────────┐
│                       │
▼                       ▼
┌─────────┐        ┌─────────┐
│   YES   │        │   NO    │
└────┬────┘        └────┬────┘
     │                  │
     │  --dry-run       │ (skip)
     │                  │
     └──────┬───────────┘
            │
            ▼
┌───────────────────────────┐
│  Run Command              │
│  /qa-task-creator ...     │
└───────────┬───────────────┘
            │
            ▼
    ┌───────────────┐
    │  --dry-run?   │
    └───────┬───────┘
            │
    ┌───────┴───────┐
    │               │
    ▼               ▼
┌─────────┐    ┌─────────┐
│   YES   │    │   NO    │
└────┬────┘    └────┬────┘
     │              │
     ▼              ▼
┌─────────┐    ┌─────────────┐
│ Preview │    │  Confirm?   │
│ & Exit  │    │  (yes/no)   │
└─────────┘    └──────┬──────┘
                      │
              ┌───────┴───────┐
              │               │
              ▼               ▼
         ┌────────┐      ┌────────┐
         │  YES   │      │   NO   │
         └────┬───┘      └───┬────┘
              │              │
              ▼              ▼
         ┌─────────┐    ┌─────────┐
         │ Create  │    │  Exit   │
         │ 4 Tasks │    └─────────┘
         └────┬────┘
              │
              ▼
         ┌─────────┐
         │  Done!  │
         └─────────┘
```

---

## Execution Flow

```
INPUT PROCESSING
├─ Parse epic ID(s)
├─ Parse --assignee flag
├─ Parse --sprint flag
├─ Parse --fix-version flag
└─ Parse --dry-run flag
         │
         ▼
PARAMETER RESOLUTION
├─ Assignee: "Name" ──> Search JIRA ──> Account ID
│   └─ Not found? ──> Warn, continue unassigned
├─ Sprint: "Name" ──> Search sprints ──> Sprint ID
│   └─ Not found? ──> Warn, continue without sprint
└─ Fix Version: Used as-is
         │
         ▼
EPIC FETCHING (for each epic)
├─ Fetch epic details (key, summary, description)
├─ Extract acceptance criteria
└─ Search related stories (up to 50)
         │
         ▼
TASK PREPARATION
├─ Task 1: [QA] Test case creation
├─ Task 2: [QA] Regression testing
├─ Task 3: [QA] Quality review
└─ Task 4: Test Execution
         │
         ▼
PREVIEW
├─ Show configuration
├─ Show all tasks to be created
└─ Show any warnings
         │
         ▼
DRY RUN MODE?
├─ YES ──> Exit (no tasks created)
└─ NO ──> Continue
         │
         ▼
USER CONFIRMATION
├─ Show "Create these tasks? (yes/no)"
├─ YES ──> Continue
└─ NO ──> Exit
         │
         ▼
TASK CREATION (for each task)
├─ Build JIRA fields
├─ Try to create task
│   ├─ Task 4: Try "Test Execution" type
│   │   └─ Failed? ──> Fallback to "Task"
│   └─ Track success/failure
└─ Continue even if errors
         │
         ▼
REPORT RESULTS
├─ Show created task keys + URLs
├─ Show any failures
└─ Summary statistics
```

---

## Parameter Auto-Resolution Flow

```
ASSIGNEE RESOLUTION
┌────────────────────────────────┐
│ Input: --assignee "Suyog Kumar"│
└────────────┬───────────────────┘
             │
             ▼
┌────────────────────────────────────────┐
│ Search JIRA:                           │
│ assignee ~ "Suyog Kumar" OR            │
│ displayName ~ "Suyog Kumar"            │
└────────────┬───────────────────────────┘
             │
    ┌────────┴────────┐
    │                 │
    ▼                 ▼
┌─────────┐      ┌──────────┐
│  Found  │      │Not Found │
└────┬────┘      └────┬─────┘
     │                │
     ▼                ▼
┌──────────────┐ ┌──────────────────┐
│ Extract      │ │ Warn user        │
│ Account ID   │ │ Continue         │
│ 712020:bc... │ │ without assignee │
└──────────────┘ └──────────────────┘


SPRINT RESOLUTION
┌────────────────────────────────┐
│ Input: --sprint "Sprint 42"    │
└────────────┬───────────────────┘
             │
             ▼
┌────────────────────────────────────────┐
│ Search active sprints:                 │
│ sprint in openSprints() AND project=DE │
└────────────┬───────────────────────────┘
             │
    ┌────────┴────────┐
    │                 │
    ▼                 ▼
┌─────────┐      ┌──────────┐
│  Found  │      │Not Found │
└────┬────┘      └────┬─────┘
     │                │
     ▼                ▼
┌──────────────┐ ┌──────────────────┐
│ Extract      │ │ Warn user        │
│ Sprint ID    │ │ Continue         │
│ 10646        │ │ without sprint   │
└──────────────┘ └──────────────────┘
```

---

## Task Creation Matrix

| Epic | Tasks Created | Assignee | Sprint | Fix Version |
|------|---------------|----------|--------|-------------|
| DE-1 | 4 (TC, RT, QR, TE) | ✓ | ✓ | ✓ |
| DE-2 | 4 (TC, RT, QR, TE) | ✓ | ✓ | ✓ |
| DE-3 | 4 (TC, RT, QR, TE) | ✓ | ✓ | ✓ |
| **Total** | **12 tasks** | **All assigned** | **All in sprint** | **All tagged** |

**Legend:**
- TC = Test Case Creation
- RT = Regression Testing
- QR = Quality Review
- TE = Test Execution

---

## Error Handling Flow

```
DURING EXECUTION
       │
       ├─ Epic not found ──────┐
       │                       │
       ├─ User not found ──────┼──> Warn, Continue
       │                       │   (Graceful degradation)
       ├─ Sprint not found ────┤
       │                       │
       ├─ Task creation fails ─┘
       │
       └─ Test Execution type ─────> Try Task type
          not available             (Automatic fallback)

FINAL RESULT
       │
       ├─ All succeeded ────> ✅ Success report
       │
       ├─ Partial success ──> ⚠️ Show succeeded + failed
       │
       └─ All failed ───────> ❌ Error report + guidance
```

---

## Use Case Decision Chart

```
START: What do you need?
       │
       ├─ Single epic, basic config
       │  └─> /qa-task-creator DE-150962
       │
       ├─ Single epic, assign to someone
       │  └─> /qa-task-creator DE-150962 --assignee "Name"
       │
       ├─ Sprint planning (multiple epics)
       │  └─> /qa-task-creator DE-1 DE-2 DE-3 --sprint "42"
       │
       ├─ Release preparation
       │  └─> /qa-task-creator DE-1 DE-2 --fix-version "2024.1"
       │
       ├─ Hotfix QA tasks
       │  └─> /qa-task-creator DE-155000 --assignee "Name" --fix-version "hotfix"
       │
       ├─ Not sure? Want to test?
       │  └─> /qa-task-creator ... --dry-run
       │
       └─ Full configuration
          └─> /qa-task-creator DE-1 --assignee "Name" --sprint "42" --fix-version "2024.1"
```

---

## Quick Decision Table

| Scenario | Command Template |
|----------|------------------|
| Just testing | `... --dry-run` |
| One epic, defaults | `DE-XXXXX` |
| One epic, assign | `DE-XXXXX --assignee "Name"` |
| Sprint planning | `DE-1 DE-2 DE-3 --sprint "N"` |
| Release prep | `DE-1 DE-2 --fix-version "X.Y"` |
| Full config | `DE-1 --assignee "N" --sprint "S" --fix-version "V"` |

---

## Field Flow Diagram

```
USER INPUT                  AUTO-RESOLUTION              JIRA FIELDS
┌──────────────┐                                     ┌─────────────────┐
│ --assignee   │──┐                                  │ assignee:       │
│ "Suyog Kumar"│  │  Search JIRA                     │   accountId:    │
└──────────────┘  └──> User lookup ────────────────>│   712020:bc...  │
                                                     └─────────────────┘
┌──────────────┐                                     ┌─────────────────┐
│ --sprint     │──┐                                  │ customfield_... │
│ "Sprint 42"  │  │  Search sprints                  │   (sprint):     │
└──────────────┘  └──> Sprint lookup ───────────────>│   10646         │
                                                     └─────────────────┘
┌──────────────┐                                     ┌─────────────────┐
│ --fix-version│──┐                                  │ fixVersions:    │
│ "2024.1"     │  │  No resolution                   │   [{name:       │
└──────────────┘  └──> Use as-is ──────────────────>│     "2024.1"}]  │
                                                     └─────────────────┘

HARDCODED FIELDS (Always applied)
┌──────────────────────────────────────────┐
│ customfield_10098: "DX-Platform-Pune"    │
│ customfield_10286: "Manual Testing"      │
│ customfield_10014: <EPIC-KEY>            │
│ priority: { name: "P3" }                 │
│ labels: ["QA", "qa-task", <EPIC-KEY>]   │
└──────────────────────────────────────────┘
```

---

## Token Efficiency Visualization

```
BEFORE OPTIMIZATION (v1.0)
┌─────────────────────────────────────────┐
│ SKILL.md: ████████████████████ (~6,500) │
└─────────────────────────────────────────┘
                   │
                   │ OPTIMIZATION
                   ▼
AFTER OPTIMIZATION (v2.0)
┌─────────────────┐  ┌──────────────────────────┐
│ SKILL.md:       │  │ REFERENCE.md:            │
│ ██████ (~1,700) │  │ ████████████ (~3,400)    │
│                 │  │ (Loaded only when needed)│
└─────────────────┘  └──────────────────────────┘

SAVINGS: 74% reduction in default context load!
```

---

**Visual Guide Version:** 2.0  
**Last Updated:** 2026-04-13  
**For Skill:** `qa-task-creator`
