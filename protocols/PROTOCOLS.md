# Protocols

Protocols are step-by-step guides for performing specific tasks or processes within our development workflow. They provide clear instructions to ensure consistency and quality.

When you are working on a particular repository, you should inspect if it has its own `protocols` directory with relevant protocols, for example:
```
<repository>/
├── protocols/
│   ├── PROTOCOLS.md (list of available protocols specific to this repository)
│   ├── coding/
│   │   └──FEATURE_TOGGLE_REMOVAL_PROTOCOL.md
│   ├── jira/
│   │   └──JIRA_REMOVE_FEATURE_TOGGLE_TEMPLATE.md
│   └── ... (all other protocol categories)
```

If it does, you should read `protocols/PROTOCOLS.md` to see the list of available protocols specific to that repository. Instructions which are repository specific should have greater weight than generic protocols found in `dx-claude/protocols` directory.

## List of available protocols

- [coding/FEATURE_TOGGLE_REMOVAL_PROTOCOL.md](coding/FEATURE_TOGGLE_REMOVAL_PROTOCOL.md): Step-by-step protocol for safely removing feature toggles from the platform-backend codebase, including analysis, code changes, and test updates.
- [jira/CREATING_JIRA_STORY.md](jira/CREATING_JIRA_STORY.md): A generic protocol for creating a Story in JIRA
- [jira/JIRA_REMOVE_FEATURE_TOGGLE_TEMPLATE.md](jira/JIRA_REMOVE_FEATURE_TOGGLE_TEMPLATE.md): Protocol for creating a JIRA ticket to remove a feature toggle, specifying required fields and acceptance criteria.
- [kibana/GENERAL_INSTRUCTIONS_TO_REQUEST_KIBANA.md](kibana/GENERAL_INSTRUCTIONS_TO_REQUEST_KIBANA.md): Specialized instructions for Elasticsearch queries via Kibana API endpoint `/internal/search/es`, including query templates, field specifications, and common use cases for log analysis.
- [kibana/CHAT_FLOW_INSTRUCTIONS.md](kibana/CHAT_FLOW_INSTRUCTIONS.md): Specialized instructions for investigating chat flow issues across multiple services (chat-window, lambda-chat-gateway, channel-integration-chat, platform-backend) using Kibana Elasticsearch queries, including tracing patterns and troubleshooting workflows.
- [kibana/UNIQUE_ERROR_SEARCH.md](kibana/UNIQUE_ERROR_SEARCH.md): Protocol for systematically discovering all unique error types in Kibana logs using iterative exclusion search while optimizing token usage.
- [memory/LONG_TERM_MEMORY.md](memory/LONG_TERM_MEMORY.md): Protocol for using Chroma MCP to maintain Claude's long-term institutional memory, including learnings from code reviews, work history documentation, and temporary information storage with proper categorization and metadata management.
