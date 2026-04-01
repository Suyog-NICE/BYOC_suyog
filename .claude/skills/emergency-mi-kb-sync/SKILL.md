---
name: "Emergency MI KB Sync"
description: "Maintain the incident KB — upload resolved incidents and NICE CXone Help Center pages so the emergency-mi-matcher has accurate historical data to work with"
when_to_use: "After resolving an incident (to store it in KB) or when refreshing Help Center content for the emergency-mi-matcher skill"
allowed-tools: "Bash(cxone-kb:*), Read, Write, WebFetch, AskUserQuestion, Skill(use-cxone-knowledge-base)"
---

# Emergency MI KB Sync

Maintains the knowledge base that powers the `emergency-mi-matcher` skill. Two responsibilities:

1. **Upload resolved incidents** — so future emergencies can match against historical patterns
2. **Upload Help Center pages** — so the matcher can reference configuration prerequisites and known limitations

## Upload Resolved Incidents

After an emergency is resolved, store it in KB using the schema in `INCIDENT_SCHEMA.md`.

**Quick path (single incident):**
```bash
cxone-kb put \
  -c work_history \
  -desc "[2026-03-15] - 98765 - Chat delivery failure after deploy" \
  -cont "<full incident content>" \
  -t dx_chat -d dx-chat -cat deployment_failure -w DX \
  -st confluence -su <confluence_url>
```

**Bulk upload** from `incidents/` directory:
```bash
bash scripts/upload-incidents-to-kb.sh          # upload all
bash scripts/upload-incidents-to-kb.sh --dry-run # preview only
```

See `INCIDENT_SCHEMA.md` for valid field values (categories, domains, teams).

## Upload Help Center Pages

Help Center pages provide configuration context for the matcher. Since pages are JS-rendered, Claude must fetch them first.

**Workflow:**
1. Use `WebFetch` to download pages listed in `helpcenter/PAGES.md`
2. Save each as `helpcenter/fetched/<slug>.md` with frontmatter (id, title, url, domain, team, category)
3. Run the upload script:

```bash
bash scripts/upload-helpcenter-to-kb.sh          # upload all
bash scripts/upload-helpcenter-to-kb.sh --dry-run # preview only
```

See `HELPCENTER_SCHEMA.md` for the entry format and valid field values.

## When to Run

- **After every resolved P1/P2 incident** — upload the incident report
- **Monthly or when pages change** — refresh Help Center content
- **When matcher results are poor** — check if recent incidents are missing from KB
