---
name: "Lab Stability: Create Bug Ticket"
description: "Create a well-structured Lab Stability bug ticket in the LBS JIRA project following the Lab Stability Reporting Process guidelines"
when_to_use: "When a user reports a lab environment issue (dev/test/staging cluster) and wants to create a bug in the CX_Lab_Stability (LBS) JIRA project"
allowed-tools: "mcp__atlassian__getConfluencePage, mcp__atlassian__createJiraIssue, mcp__atlassian__getJiraProjectIssueTypesMetadata, mcp__atlassian__getJiraIssueTypeMetaWithFields, AskUserQuestion"
---

# Lab Stability Bug Creation

## Purpose

Create a properly structured bug ticket in the [CX_Lab_Stability (LBS)](https://nice-ce-cxone-prod.atlassian.net/browse/LBS) project following the [Lab Stability Reporting Process](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/618922862/Lab+Stability+Reporting+Process).

## When to Use This Skill

- User reports an issue on a lab environment (test/staging/dev cluster)
- User wants to file a Network, DBA, or System problem (not a product code bug)
- User asks to create a ticket in LBS project

## Before Creating — Check for Duplicates

Remind the user to check the [Lab Stability Dashboard](https://nice-ce-cxone-prod.atlassian.net/jira/dashboards/14020) for existing open bugs before proceeding.

## Gather Required Information

Use `AskUserQuestion` if any of the following are missing:

| Field | Description |
|-------|-------------|
| **Cluster** | e.g. `SO32`, `TO14` |
| **Affected BUs/Tenants** | Business unit IDs affected |
| **Issue description** | What is broken — actual vs expected behavior |
| **Steps to reproduce** | Actual steps to reproduce the issue |
| **When it started** | Timestamp or approximate time |
| **Label** | `Test_Stability` (test cluster) or `Stage_Stability` (staging cluster) |
| **Priority** | P1 (critical/blocking) / P2 (broken functionality) / P3 (degraded) / P4 (minor) |

## Creating the Ticket

**Project:** `LBS` | **Issue type:** `Bug` | **Priority:** required — never leave as `None`

Use `mcp__atlassian__createJiraIssue` with this description template:

```markdown
**Where:**
Cluster <cluster>
Business Units (tenants): <BU IDs>

**When:**
<timestamp or "under investigation — update with first occurrence">

**Scope:**
- <what IS happening>
- <what is NOT happening — helps narrow down the problem>

**Steps to Reproduce:**
1. <step 1>
2. <step 2>
3. ...

**Expected Behavior:**
<what should happen>

**Actual Behavior:**
<what is actually happening>

**Affected Tenants:**
- BU <id>

**Logs:**
[Attach relevant API/sync/DB logs here]

**Screenshots/Videos:**
[Attach evidence here]
```

### Priority field format

Pass priority as `{"id": "<id>"}` in `additional_fields`:

| Priority | ID |
|----------|----|
| P1 | `10000` |
| P2 | `10001` |
| P3 | `10002` |
| P4 | `10003` |

### Label

Pass as `{"labels": ["Stage_Stability"]}` or `{"labels": ["Test_Stability"]}`.

## After Creating the Ticket

Tell the user to complete these steps manually (Claude cannot post to Teams):

1. **Create a Teams thread** in the appropriate channel:
   - [Test Channel](https://teams.microsoft.com/l/channel/19%3A09397863e03e4cb5a978679d253c067f%40thread.skype/Test?groupId=08595fb6-5691-4b35-9417-c8b00448bac4&tenantId=7123dabd-0e87-4da9-9cb9-b7ec82011aad)
   - [Staging Channel](https://teams.microsoft.com/l/channel/19%3A246df603780143dbb540ade957f3cd97%40thread.skype/Staging?groupId=08595fb6-5691-4b35-9417-c8b00448bac4&tenantId=7123dabd-0e87-4da9-9cb9-b7ec82011aad)
   - [Dev Channel](https://teams.microsoft.com/l/channel/19%3A621f146352a642ebbb9cfc03a770c7c1%40thread.skype/Dev?groupId=08595fb6-5691-4b35-9417-c8b00448bac4&tenantId=7123dabd-0e87-4da9-9cb9-b7ec82011aad)
2. **Thread title format:** `<Brief description> - <Issue ID e.g. LBS-3109>`
3. **@ the responsible team manager** in the thread
4. **Link the Teams thread** at the top of the JIRA description (Ctrl+K)
5. **Stay engaged** — the reporter drives the bug to resolution

## Example

Ticket created for SO32 skill sync issue:
- **Summary:** `Skill created in ACD not synchronized to Digital - SO32`
- **Priority:** P2 | **Label:** `Stage_Stability`
- **Result:** [LBS-3109](https://nice-ce-cxone-prod.atlassian.net/browse/LBS-3109)
