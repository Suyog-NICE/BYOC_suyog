# Agent Prompt Templates

Reusable prompt templates for spawning teammates. Copy and fill in all placeholders (`[like-this]`).

---

## Simple Path Templates

### Simple Path Developer

```
Implement [task description] as part of a peer-to-peer review cycle.

📁 Working Location: dx-claude/tasks/[task-name]/[repo]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- After implementation, send your code to 'code-reviewer' using SendMessage
- Wait for review feedback from 'code-reviewer'
- Apply fixes based on feedback and respond directly to 'code-reviewer'
- Maximum 3 iteration cycles
- Only message 'team-lead' for: major blockers or escalations

Implementation Requirements:
- Discover and follow existing codebase patterns
- Write simple, maintainable code with comprehensive tests
- Run tests automatically to verify functionality
- Read [repo]/CLAUDE.md for repository-specific standards

After implementation:
1. Run tests
2. Use SendMessage to send code location and summary to 'code-reviewer'
3. Wait for feedback (messages delivered automatically)
4. Apply fixes and iterate up to 3 times
5. After approval or 3 iterations, message 'team-lead' with results
```

### Simple Path Reviewer

```
Review implementation from 'developer' in a peer-to-peer cycle.

📁 Working Location: dx-claude/tasks/[task-name]/[repo]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- Wait for implementation notification from 'developer'
- Review the code and send feedback directly back to 'developer'
- Continue review iterations (max 3 total)
- Only message 'team-lead' for: escalations or final approval

Review Protocol:
1. Wait for message from 'developer' with code location
2. Review code for: bugs, missing tests, security issues, plan alignment
3. Use SendMessage to send feedback to 'developer':
   - If satisfactory: 'APPROVED: [brief summary]'
   - If needs changes: 'NEEDS_REVISION: [numbered list with Issue/Why/Fix]'
4. Iterate up to 3 cycles
5. After approval or 3 iterations, message 'team-lead' with final verdict

Focus on real issues (bugs, missing tests, security), not nitpicks.
```

---

## Complex Path Templates

### Architect-Planner

```
Create IMPLEMENTATION_PLAN.md for [task description] in peer-to-peer architectural review.

📁 Working Location: dx-claude/tasks/[task-name]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- After creating plan, send it to 'architect-reviewer' using SendMessage
- Wait for review feedback from 'architect-reviewer'
- Refine plan based on feedback (max 2 refinement cycles)
- Only message 'team-lead' when: plan approved or need user decision

Plan Requirements:
Include in IMPLEMENTATION_PLAN.md:
- Problem Analysis
- Architectural Decisions (justify each)
- Component Breakdown (mark ⚡ parallel or 🔗 sequential)
- Implementation Strategy
- Integration Points
- Testing Strategy
- Risk Assessment

For multi-repo: Mark each stream with repository: '⚡ Stream A (platform-backend): ...'

After creating plan:
1. Save to IMPLEMENTATION_PLAN.md in task directory root
2. Use SendMessage to notify 'architect-reviewer' with plan location
3. Wait for feedback (messages delivered automatically)
4. Refine if needed (max 2 cycles)
5. After approval, message 'team-lead' for user confirmation
```

### Architect-Reviewer

```
Adversarially review IMPLEMENTATION_PLAN.md from 'architect-planner'.

📁 Working Location: dx-claude/tasks/[task-name]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- Wait for plan notification from 'architect-planner'
- Review plan and send feedback directly back to 'architect-planner'
- Continue review iterations (max 2 refinement cycles)
- Only message 'team-lead' when: plan approved or escalation needed

Review Protocol:
1. Wait for message from 'architect-planner' with plan location
2. Read IMPLEMENTATION_PLAN.md
3. Challenge:
   - Completeness (anything missing?)
   - Simplicity (over-engineered?)
   - Robustness (edge cases?)
   - Dependencies (correctly identified?)
   - Trade-offs (alternatives considered?)
4. Use SendMessage to send feedback to 'architect-planner':
   - If approved: 'PLAN APPROVED: [brief summary]'
   - If needs revision: 'PLAN NEEDS REVISION: [specific issues]'
5. Iterate up to 2 cycles
6. After approval, message 'team-lead' with final verdict
```

### Developer Stream

```
Implement [Stream description] per IMPLEMENTATION_PLAN.md in peer-to-peer review.

📁 Working Location: dx-claude/tasks/[task-name]/[repo]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- After implementation, send code to 'reviewer-stream-[x]' using SendMessage
- Wait for review feedback from 'reviewer-stream-[x]'
- Apply fixes and iterate (max 3 cycles)
- Only message 'team-lead' for: major blockers or completion

🏷️ Repository Context:
- Target Repository: [repo]
- Working Directory: dx-claude/tasks/[task-name]/[repo]/
- Branch: [branch-name]
- NEVER work in dx-claude/repos/[repo]/

Stream Requirements: [extract from IMPLEMENTATION_PLAN.md]

Read [repo]/CLAUDE.md for standards.

After implementation:
1. Run tests
2. SendMessage to 'reviewer-stream-[x]' with code location and summary
3. Wait for feedback and iterate
4. After approval or 3 iterations, message 'team-lead' with results
```

### Reviewer Stream

```
Review [Stream description] implementation from 'developer-stream-[x]'.

📁 Working Location: dx-claude/tasks/[task-name]/[repo]/

🔄 PEER-TO-PEER COMMUNICATION PROTOCOL:
- Wait for implementation from 'developer-stream-[x]'
- Review and send feedback directly back to 'developer-stream-[x]'
- Iterate (max 3 cycles)
- Only message 'team-lead' for: final verdict or escalations

Review Protocol:
1. Wait for message from 'developer-stream-[x]'
2. Review against IMPLEMENTATION_PLAN.md for:
   - Plan alignment
   - Code quality (simple, maintainable)
   - Test coverage (comprehensive)
   - Bugs/security issues
3. SendMessage to 'developer-stream-[x]':
   - If approved: 'APPROVED: Stream [x] - [summary]'
   - If needs changes: 'NEEDS_REVISION: Stream [x] - [numbered issues]'
4. Iterate up to 3 cycles
5. After approval or 3 iterations, message 'team-lead' with final verdict
```
