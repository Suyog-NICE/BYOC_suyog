# QA Task Creator Skill

> Automated QA task generation for epics in JIRA with smart parameter resolution and batch processing

## 📚 Documentation Index

| Document | Purpose | Best For |
|----------|---------|----------|
| **[SKILL.md](SKILL.md)** | Complete skill instructions | Implementation & development |
| **[CHEAT_SHEET.md](CHEAT_SHEET.md)** | Comprehensive command guide | Learning & reference |
| **[QUICK_REFERENCE.md](QUICK_REFERENCE.md)** | One-page summary | Quick lookup & printing |
| **[WORKFLOW_DIAGRAM.md](WORKFLOW_DIAGRAM.md)** | Visual flowcharts | Understanding logic |
| **[REFERENCE.md](REFERENCE.md)** | Detailed specs & troubleshooting | Deep dive & debugging |

## 🚀 Quick Start

### Basic Usage
```bash
/qa-task-creator DE-150962
```

### With All Options
```bash
/qa-task-creator DE-150962 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

### Batch Processing
```bash
/qa-task-creator DE-150962 DE-150963 DE-150964
```

### Preview Mode
```bash
/qa-task-creator DE-150962 --dry-run
```

## ✨ Features

- ✅ **Auto-Resolution**: Assignee display name → account ID, Sprint name → sprint ID
- ✅ **Batch Processing**: Create tasks for multiple epics in one command
- ✅ **Dry Run Mode**: Preview without creating tasks
- ✅ **Dynamic Fix Version**: Set version at runtime
- ✅ **Graceful Degradation**: Warns but continues if parameters fail to resolve
- ✅ **Enhanced Context**: Task descriptions include epic acceptance criteria and related stories
- ✅ **Issue Type Fallback**: Automatically falls back from Test Execution to Task if needed
- ✅ **Token Efficient**: Optimized from ~6,500 to ~1,700 tokens (74% reduction)

## 📊 What Gets Created

For each epic, creates 4 tasks:

1. **[QA] Test case creation** - Task
2. **[QA] Regression testing** - Task
3. **[QA] Quality review** - Task
4. **Test Execution** - Test Execution (or Task)

**Configuration:**
- Team: DX-Platform-Pune
- Task Type: Manual Testing
- Priority: P3
- Labels: QA, qa-task, <EPIC-KEY>

## 📖 Which Document to Use?

### I want to...

- **Learn the skill quickly** → [CHEAT_SHEET.md](CHEAT_SHEET.md) (27+ examples)
- **Print a reference card** → [QUICK_REFERENCE.md](QUICK_REFERENCE.md) (1 page)
- **Understand the logic** → [WORKFLOW_DIAGRAM.md](WORKFLOW_DIAGRAM.md) (visual)
- **Find specific examples** → [CHEAT_SHEET.md](CHEAT_SHEET.md) (organized by category)
- **Troubleshoot issues** → [REFERENCE.md](REFERENCE.md) (detailed errors)
- **See complete task templates** → [REFERENCE.md](REFERENCE.md) (all 4 tasks)
- **Implement the skill** → [SKILL.md](SKILL.md) (step-by-step instructions)
- **Check field mappings** → [REFERENCE.md](REFERENCE.md) (JQL queries)

## 🎯 Common Workflows

### Sprint Planning
```bash
# 1. Preview
/qa-task-creator DE-1 DE-2 DE-3 --assignee "QA Lead" --sprint "Sprint 42" --dry-run

# 2. Create
/qa-task-creator DE-1 DE-2 DE-3 --assignee "QA Lead" --sprint "Sprint 42"
```

### Release Preparation
```bash
/qa-task-creator DE-10 DE-11 DE-12 --fix-version "2024.2.0" --sprint "Release Sprint"
```

### Hotfix QA
```bash
/qa-task-creator DE-155000 --assignee "Suyog Kumar" --fix-version "2024.1.1-hotfix"
```

## 💡 Pro Tips

1. **Always dry-run first** when trying new parameter combinations
2. **Batch 3-10 epics** at a time for optimal performance
3. **Use fix version** for release tracking
4. **Check active sprints** in dry-run output if sprint resolution fails

## ⚠️ Common Issues

| Issue | Solution |
|-------|----------|
| Sprint not found | Use exact name from active sprints (check dry-run output) |
| Assignee not found | Verify spelling or assign manually after creation |
| "Unknown skill" | Restart Claude Code to load skill |

## 📈 Version History

### v2.0 (2026-04-13) - Major Enhancement
- ✅ Assignee auto-resolution (display name → account ID)
- ✅ Sprint auto-resolution (sprint name → sprint ID)
- ✅ Dynamic fix version support
- ✅ Dry-run mode for preview
- ✅ Batch processing for multiple epics
- ✅ Enhanced task descriptions with epic context
- ✅ Test Execution issue type fallback
- ✅ 74% token reduction (6,500 → 1,700)

### v1.0 (Initial)
- Basic QA task creation for single epic
- Manual assignee and sprint values
- 4 standard tasks per epic

## 👥 Team

**Created by:** Suyog Kumar  
**Team:** DX-Platform-Pune  
**Last Updated:** 2026-04-13

## 🔗 Related Skills

- **[jira-test-case-generator](../jira-test-case-generator/)** - Creates detailed test case scenarios (use after test case creation task)
- **[jira-story-creation](../jira-story-creation/)** - Create JIRA stories

## 📊 File Structure

```
qa-task-creator/
├── README.md              (this file - overview & navigation)
├── SKILL.md               (248 lines, ~1,700 tokens - main instructions)
├── CHEAT_SHEET.md         (comprehensive command reference)
├── QUICK_REFERENCE.md     (one-page quick lookup)
├── WORKFLOW_DIAGRAM.md    (visual flowcharts & decision trees)
└── REFERENCE.md           (672 lines - templates, mappings, troubleshooting)
```

## 🎓 Learning Path

1. **Start here:** [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - Get the basics (5 min)
2. **Practice:** Use `--dry-run` flag to experiment
3. **Deep dive:** [CHEAT_SHEET.md](CHEAT_SHEET.md) - See all examples (15 min)
4. **Visual:** [WORKFLOW_DIAGRAM.md](WORKFLOW_DIAGRAM.md) - Understand the flow (10 min)
5. **Expert:** [REFERENCE.md](REFERENCE.md) - Master troubleshooting (30 min)

## 📞 Support

For issues or questions:
1. Check [REFERENCE.md](REFERENCE.md) troubleshooting section
2. Review [CHEAT_SHEET.md](CHEAT_SHEET.md) examples
3. Contact DX-Platform-Pune team

---

**Happy QA Task Creating!** 🎉

*Remember: Always `--dry-run` first!* ✨
