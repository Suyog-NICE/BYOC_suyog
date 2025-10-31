---
name: "JIRA: Create Story"
description: "Create a new JIRA Story with proper structure, fields, and acceptance criteria for the Digital Prague team (project) - When user requests creating a new JIRA story or ticket for development work"
when_to_use: "When user requests creating a new JIRA story or ticket for development work"
allowed-tools: "mcp__atlassian__jira_create_issue, AskUserQuestion"
---

# Create Story in JIRA

**⚠️ Check for Specialized JIRA Skills First**: This is a general-purpose JIRA story creation skill. Before using this skill, check if there are more specific JIRA skills available for your particular use case (e.g., feature toggle removal, specific ticket archetypes, etc.). Use specialized skills when available as they provide tailored templates and guidance.

When creating Story in JIRA, please ensure the ticket includes the following sections and details to facilitate clear understanding and execution of the task.
The **Acceptance Criteria** belong only in the **JIRA Acceptance Criteria (customfield_10039)**, do not include them in the **JIRA Description**.

Write a summary before actually executing the creation of the ticket and ask user for confirmation. In the summary, each field should be on its own line.

## JIRA Fields

- **JIRA Project Name** CX_Digital_Engagement
- **JIRA Project Key** DE
- **JIRA Type** Story
- **JIRA Team Name** Digital Prague
- **JIRA Components** DX Platform
- **JIRA Priority** P1 | P2 | P3 | P4 (usually use P2 or P3)
- **JIRA Story Points (customfield_10038)** 1 | 2 | 3 | 5 (1 being very small effort, 5 being very large effort)
- **JIRA Release Method (customfield_10150)** {"id": "12490"} (Pipeline)
- **JIRA Title** [component] Story title
- **JIRA Description** Detailed description of the task, including context, rationale, and any relevant links or references.
- **JIRA Acceptance Criteria (customfield_10039)** Use rich text document format:
  ```json
  {
    "version": 1,
    "type": "doc",
    "content": [
      {
        "type": "paragraph",
        "content": [
          {
            "type": "text",
            "text": "- Your acceptance criteria A\n- Your acceptance criteria B"
          }
        ]
      }
    ]
  }
  ```
