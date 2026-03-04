---
name: "Emergency MI Matcher"
description: "During an emergency, search historical incidents in KB to identify likely root cause and which team should resolve it"
when_to_use: "When a production emergency or major incident (MI) occurs and you need to quickly identify root cause and the right team to engage based on past similar incidents"
allowed-tools: "Bash(cxone-kb:*), AskUserQuestion, Skill(use-cxone-knowledge-base)"
---

# Emergency MI Matcher

## Purpose

During a live emergency, quickly find similar past incidents from the knowledge base to:
- **Identify the most likely root cause** based on historical patterns
- **Identify which team(s) to engage** and who resolved similar issues before
- **Surface key remediation actions** that worked in the past

All historical incidents are stored in the KB `work_history` collection.

## When to Use This Skill

- Production emergency is occurring and root cause is unknown
- You need to know which team to page first
- You want to cross-reference symptoms against known past incidents

## Core Workflow

### Step 1: Gather Emergency Context

Use `AskUserQuestion` to collect:
- **Symptoms**: What is happening? (e.g. "agents can't log in", "no messages delivered", "high error rate on chat")
- **Affected service/component**: (e.g. chat, voice, MAX, platform, routing)
- **Priority/severity** if known (P1–P4)
- **Business impact**: which customers or BUs are affected

### Step 2: Multi-Query KB Search

Run 2–3 semantic searches targeting different angles of the problem.
Use short, descriptive keyword phrases for best semantic matching:

```bash
# Search by primary symptom
cxone-kb list -c work_history -s "<symptom description>" -l 10 -j

# Search by affected service
cxone-kb list -c work_history -s "<service name> failure" -l 10 -j

# Search by impact type if applicable
cxone-kb list -c work_history -s "<impact e.g. agents unable to login>" -l 10 -j
```

**Tips for good search queries:**
- Use plain language describing the failure, not jargon
- Try both specific ("MAX login failure") and general ("unable to log in") queries
- Include service names: `chat`, `voice`, `platform`, `routing`, `ACD`, `MAX`, `WFM`

### Step 3: Analyze Results

From the returned incidents, extract and aggregate:

**Root Causes** — look for `Suspected Root Cause:` field in each incident:
- List all unique root causes found
- Count how many incidents share each root cause
- Rank by frequency

**Teams** — look for `Team Resources Engaged` field:
- Which teams were engaged and actually resolved similar issues
- Note the Tech Lead role if visible

**Remediations** — look for `Remediation:` field:
- What actions were taken that fixed it
- Any rollbacks, restarts, or carrier-side actions

### Step 4: Present Findings

Output a structured summary:

```
## Emergency Analysis: [Short symptom description]

### Most Likely Root Causes (ranked by historical frequency)
1. [Root cause] — seen in N similar incidents
2. [Root cause] — seen in N similar incidents

### Recommended Teams to Engage
- **[Team name]** — resolved [N] similar incidents (e.g. Voice Operations, DevOps, Platform)

### Top Matching Past Incidents
| Case | Date | Priority | Summary | Root Cause |
|------|------|----------|---------|------------|
| 12345 | 2025-04-01 | P2 | ... | ... |

### Key Remediation Actions from Past Incidents
- [Action 1]
- [Action 2]
```

## Common Teams Reference

Based on historical incidents, common teams engaged:
- **Voice Operations** — voice/phone line issues, carrier problems
- **DevOps / Platform** — infrastructure, deployments, database issues
- **R&D / Development** — application bugs, code-level fixes
- **Customer Carrier** — BYOC (Bring Your Own Carrier) issues

## Example Searches for Common Emergency Types

| Emergency Type | Suggested KB Query |
|---|---|
| Agents can't log in | `"unable to login MAX agent"` |
| No calls / phone lines down | `"phone lines no calls received"` |
| Chat not working | `"chat messages not delivered"` |
| High error rate | `"platform errors high error rate"` |
| Routing issues | `"contacts not routed agents skilled"` |
| Performance degradation | `"slow response timeout platform"` |

## Best Practices

- **Run multiple queries** — one query may miss key incidents; vary wording
- **Prioritize recent matches** — check incident dates, older root causes may be fixed
- **Cross-reference teams** — if multiple teams appear, list all with context
- **Note unresolved causes** — if `Suspected Root Cause` says "under investigation", flag it
- **Check priority** — P1 incidents may have more detailed root cause analysis
