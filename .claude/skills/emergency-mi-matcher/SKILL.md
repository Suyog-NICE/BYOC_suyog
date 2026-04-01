---
name: "Emergency MI Matcher"
description: "During an emergency, correlate live deployment data and historical incidents to identify likely root cause, affected services, and which team should resolve it"
when_to_use: "When a production emergency or major incident (MI) occurs and you need to quickly identify root cause and the right team to engage"
allowed-tools: "Bash(cxone-kb:*), Read, AskUserQuestion, Skill(use-cxone-knowledge-base), mcp__jenkins__query_items, mcp__jenkins__get_build, mcp__jenkins__get_build_parameters, mcp__jenkins__get_running_builds, WebFetch"
---

# Emergency MI Matcher

Correlates live Jenkins deployment data with historical incident KB records to quickly identify the root cause of a production emergency and the right team to engage.

**Use this skill when:** A P1/P2 production incident is reported and you need rapid triage — especially when symptoms match a recent deployment or a recurring failure pattern.

---

### 1. Gather Context

Ask for: **symptoms**, **affected service**, **environment/region**, **priority** (P1-P4), **business impact**.

### 2. Check Recent Deployments (Jenkins)

```
mcp__jenkins__query_items(fullname_pattern="deploy*<service-name>*")
mcp__jenkins__get_build(fullname="<job>")            # within 6h?
mcp__jenkins__get_build_parameters(fullname="<job>") # version, branch
mcp__jenkins__get_running_builds()                   # anything running?
```

Job patterns: `deploy*platform-backend*`, `deploy*channel-integration*`, `deploy*chat*`, `deploy*routing*`, `deploy*acd*`, `deploy*voice*`

### 3. Check Service Dependencies

Read `SERVICE_DEPENDENCIES.md` — find upstream services and check their deployments too.

### 4. Search KB

**Historical incidents** — 2-3 searches from different angles, extract `Suspected Root Cause:`, `Team Resources Engaged`, `Remediation:`, `Caused by change:`:

```bash
cxone-kb list -c work_history -s "<symptom>" -l 10 -j
cxone-kb list -c work_history -s "<service> failure" -l 10 -j
cxone-kb list -c work_history -s "<impact>" -l 10 -j
```

Also try `-cat <category>` or `-d <domain>` filters. For helpcenter docs (config requirements, known limitations):

```bash
cxone-kb list -c work_history -s "[helpcenter] <symptom or service>" -l 5 -j
```

If empty, use `WebFetch` to fetch pages listed in `emergency-mi-kb-sync/helpcenter/PAGES.md`.

**Example searches by emergency type:**

| Emergency type | Suggested search queries |
|---|---|
| Chat messages not delivered | `"chat message delivery failure"`, `"channel-integration-chat"`, `"lambda-chat-gateway timeout"` |
| Agents can't log in / 401 errors | `"authentication failure"`, `"platform-backend 401"`, `"token validation"` |
| Routing not working | `"routing-integration failure"`, `"case not assigned"`, `"queue overflow"` |
| High latency / timeouts | `"response time degradation"`, `"OpenSearch slow"`, `"Valkey connection"` |
| Webhooks not firing | `"webhook delivery failure"`, `"outbound webhook"`, `"channel callback"` |
| Digital channels down | `"digital channel outage"`, `"entity-management"`, `"channel configuration"` |

### 5. Score Each Candidate Root Cause (0-100)

> **Note:** Point values are heuristic — calibrate based on your team's experience over time.

| Signal | Points |
|---|---|
| Deployment to affected service in last 6h | +40 |
| Deployment to upstream dependency in last 6h | +25 |
| KB match has "Caused by change: Yes" AND deployment found | +15 |
| Top-3 KB semantic match | +20 |
| KB match at position 4-10 | +10 |
| Each additional KB incident with same root cause | +5 (max +15) |
| KB match < 3 months old | +10 |
| KB match has exact same symptom + same service | +10 |
| KB match > 1 year old | -10 |

70-100 = **HIGH** (act now) · 40-69 = **MEDIUM** (verify first) · 15-39 = **LOW** · 0-14 = UNLIKELY

### 6. Present Findings

```
## Emergency Analysis: [symptom]

Deployment: [FOUND/NONE] — [service] v[X.Y.Z] at [time] → [Rollback recommended / none]
Upstream:   [services that could be root cause]
Downstream: [cascade risk]

### Root Causes
1. [90/100 HIGH] Bad deploy of platform-backend v3.45.2 — case 12345 (2025-04)
   → Rollback to v3.45.1
2. [35/100 LOW] OpenSearch capacity
   → Check metrics if rollback doesn't help

### Teams to Engage
- [Team] — resolved N similar incidents
```

**Common Teams Reference:**

| Team | Slack | Responsibilities |
|---|---|---|
| `dx_platform` | #dx-platform | platform-backend, core APIs, routing, users |
| `dx_chat` | #dx-chat | channel-integration-chat, lambda-chat-gateway, chat-window |
| `dx_channels` | #dx-channels | Non-chat channel integrations (email, social, WA) |
| `dx_devops` | #dx-devops | AWS infra, deployments, RDS, Valkey, OpenSearch |
| `dx_mobile_sdk` | #dx-mobile-sdk | Mobile SDK issues |

### 7. After Resolution

Store the incident in KB — use the `/emergency-mi-kb-sync` skill for template and upload instructions.

---

## Example: End-to-End Scenario

**Situation:** "Agents report chat messages not appearing since ~14:00. Affecting EU1 PROD."

1. **Gather:** symptom=messages not appearing, service=chat, region=EU1, priority=P1
2. **Jenkins check:** `mcp__jenkins__query_items(fullname_pattern="deploy*channel-integration-chat*")` → finds `channel-integration-chat v2.11.4` deployed at 13:47
3. **Upstream check:** `SERVICE_DEPENDENCIES.md` → lambda-chat-gateway is upstream; check its last deploy → none in 24h
4. **KB search:** `cxone-kb list -c work_history -s "chat message delivery failure" -l 10 -j` → finds incident from 2025-02 with same symptom, root cause: bad deploy of channel-integration-chat, remediation: rollback
5. **Score:** deploy found +40, KB match top-3 +20, "Caused by change: Yes" +15, same symptom +10 = **85/100 HIGH**
6. **Output:** Recommend rollback of channel-integration-chat to v2.11.3, engage `dx_chat` team
