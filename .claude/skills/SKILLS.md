# Skills

Skills are modular capabilities that extend Claude's functionality in Claude Code. They provide step-by-step guides, specialized knowledge, and tool permissions for performing specific tasks within our development workflow.

## Repository-Specific Skills

When working on a particular repository, you should check if it has its own skills directory. The `scripts/update-repository-skills.sh` script automatically aggregates repository-specific skills:

```
<repository>/
├── .claude/skills/
│   ├── platform-backend-feature-toggle-removal/ (symlink, built using <repo-name>-<skill-name>)
│   ├── jira-story-creation/
│   └── kibana-general-usage/
```

Repository skills are automatically prefixed and symlinked to the global skills directory:
- `repos/platform-backend/.claude/skills/feature-toggle-removal/` → `skills/platform-backend-feature-toggle-removal/`

Instructions from repository-specific skills have greater weight than global skills.

## Available Skills

### Getting Started
- **[user-onboarding](user-onboarding/SKILL.md)**: Interactive guide to onboard new users to the dx-claude development environment, showcasing powerful multi-repo and parallel task capabilities with step-by-step guidance.
- **[environment-setup-verification](environment-setup-verification/SKILL.md)**: Comprehensive verification of dx-claude environment setup including tools, configuration files, repositories, and MCP integrations with automated checks and troubleshooting guidance.

### Task Management
- **[read-task](read-task/SKILL.md)**: Load all markdown files from a task directory to quickly understand task context, status, and plan. Essential for resuming work, checking task status, or reviewing what a task is about without manually reading multiple files.

### Development Workflows
- **[task-implementation-simple](task-implementation-simple/SKILL.md)**: Implementation workflow using Developer and Code-Reviewer agents with iterative feedback loop (max 3 iterations). Provides built-in code review and refinement cycles before requesting user input.
- **[task-implementation-complex](task-implementation-complex/SKILL.md)**: Architectural planning with adversarial review, parallel execution, and cross-repo integration. For complex features (3+ components, architectural decisions, or multi-repository work). Supports parallel work stream execution across multiple repositories with explicit repository context, cross-repo integration review for API/configuration contract validation, and comprehensive workflow tracking with separate iteration counts per stream.

### JIRA Workflows
- **[jira-story-creation](jira-story-creation/SKILL.md)**: Create JIRA stories with proper Digital Prague team structure, fields, and acceptance criteria for development work.
- **[jira-devops-refinement](jira-devops-refinement/SKILL.md)**: Analyze JIRA tickets for devops refinement meetings, providing implementation summaries, story point estimation (1-3 scale), and subtask breakdown for complex items. Identifies multiple solution approaches when applicable. Used by the scrum-master agent for technical analysis.
- **[jira-epic-creation](jira-epic-creation/SKILL.md)**: Create JIRA epics with comprehensive structure including problem statement, solution approach, implementation components, open questions, and acceptance criteria. Includes guidance on team assignment and fields requiring manual updates.
- **[jira-bug-creation](jira-bug-creation/SKILL.md)**: Create JIRA bug tickets with correct priority format (P1-P4), JIRA wiki markup descriptions, and structured reproduction steps for the Digital team.
- **[jira-test-creation](jira-test-creation/SKILL.md)**: Create JIRA Test issues in bulk with proper naming conventions, priority, and epic linking via "Test" link type. Supports batch creation from parameterized test matrices.
- **[qa-task-creator](qa-task-creator/SKILL.md)**: Create standard QA tasks for epics with team inheritance from epic, auto-resolved assignee/sprint, optional labels, dynamic fix version, batch processing, and dry-run mode. Creates 4 tasks per epic (Test Case Creation, Regression Testing, Quality Review, Test Execution) with enhanced context from epic acceptance criteria and related stories.
- **[test-case-generator](test-case-generator/SKILL.md)**: Automatically generates 4-5 important test cases for each story under a given epic. Creates Test issues in JIRA with proper test case structure (preconditions, test steps, expected results) and links them to their respective stories. Covers happy path, edge cases, negative scenarios, integration, and performance/security tests.
- **[lab-stability-bug-creation](lab-stability-bug-creation/SKILL.md)**: Create a well-structured Lab Stability bug ticket in the LBS (CX_Lab_Stability) JIRA project. Includes duplicate check guidance, description template, label/priority selection, and post-creation steps (Teams thread, linking).
- **[story-splitting](story-splitting/SKILL.md)**: Split large JIRA tickets into small, vertical-slice stories using the Humanizing Work flowchart methodology with 9 splitting patterns, INVEST validation, and evaluation rules for choosing optimal splits.

### PHP Development
- **[php-upgrade](php-upgrade/SKILL.md)**: Multi-phase orchestration for PHP version upgrades across platform-backend and all first-party BrandEmbassy dependencies. Covers remote dependency analysis, breaking changes research, 3rd-party resolution, first-party package upgrades, platform-backend changes, infrastructure preparation (Docker, infra-ci, infra-ansible), and CI validation. All changes are backwards-compatible with source PHP version.
- **[php-phpstan-analysis](php-phpstan-analysis/SKILL.md)**: Step-by-step protocol for running targeted PHPStan analysis in PHP projects for optimal performance, focusing on specific code paths and modules to improve code quality efficiently.
- **[php-ecs-diff](php-ecs-diff/SKILL.md)**: Performance-optimized Easy Coding Standard tool using diff commands that only process changed files instead of entire codebase for faster coding standards enforcement.
- **[php-rector-diff](php-rector-diff/SKILL.md)**: Performance-optimized Rector refactoring tool using diff commands that only process changed files instead of entire codebase for faster refactoring workflow.
- **[platform-php-unblock-features](platform-php-unblock-features/SKILL.md)**: After PHP upgrade rollout to all production environments, drops backward-compatibility with older PHP versions and enables use of new language features by setting the new minimum supported PHP version.

### Kibana & Log Analysis
- **[kibana-general-instructions](kibana-general-instructions/SKILL.md)**: Foundation instructions for Elasticsearch queries via Kibana API endpoint with proper field specification, time ranges, and query patterns.
- **[kibana-chat-flow-investigation](kibana-chat-flow-investigation/SKILL.md)**: Investigate chat flow issues across multiple services (chat-window, lambda-chat-gateway, channel-integration-chat, platform-backend) using specialized Elasticsearch queries with tracing patterns and troubleshooting workflows.
- **[kibana-error-discovery](kibana-error-discovery/SKILL.md)**: Systematically discover all unique error types in Kibana logs using iterative exclusion search while optimizing token usage.
- **[kibana-tracing](kibana-tracing/SKILL.md)**: Trace requests across DFO components using ctxt_trace_id, ctxt_caller_service_id, and distributed tracing headers. Includes query patterns for following traces across services, finding slow requests, and debugging cross-service errors.
- **[kibana-traffic-aggregation-by-integration](kibana-traffic-aggregation-by-integration/SKILL.md)**: Aggregate traffic by business unit for specific integration types using composite aggregations with pagination support for millions of records. Includes templates for basic traffic analysis, error rates, performance metrics, and high-traffic unit filtering.
- **[kibana-investigate](kibana-investigate/SKILL.md)**: Generic config-driven investigation of anomaly spikes in Kibana logs — detects spikes, directly investigates known trace/request IDs, searches by message pattern, or aggregates attribute distributions (brand, SDK platform/version). Fetches related logs and adaptively analyzes root causes. Supports YAML investigation configs for different patterns.
- **[chat-errors-analyse](chat-errors-analyse/SKILL.md)**: Daily chat error cycle — fetches errors from Kibana across all chat configs (channel-integrations-chat, lambda-chat-gateway, livechat-window), classifies each as NEW/RECURRING/ESCALATING by comparing against knowledge-base history, stores today's errors, and outputs a diff summary of what changed.

### Database & SQL
- **[sql-select-api-usage](sql-select-api-usage/SKILL.md)**: Execute SQL queries against Digital environment databases using php-sql-select API for tenant information and database investigation. Provides query templates for common use cases like tenant name lookup by business unit ID, with environment-specific SSH tunnel port mapping.

### Infrastructure & Connectivity
- **[ssh-tunnel-management](ssh-tunnel-management/SKILL.md)**: Establish, verify, and manage SSH tunnels to Digital environments for accessing internal services. Includes environment connection map (bastion IPs, ports), tunnel establishment commands, EU1 legacy access pattern (SSH remote exec), port conflict resolution, and troubleshooting guide.

### Incident Response & Emergencies
- **[emergency-mi-matcher](emergency-mi-matcher/SKILL.md)**: During an emergency, correlate live deployment data and historical incidents to identify likely root cause, affected services, and which team should resolve it. Includes Jenkins deployment correlation, confidence scoring (0-100), service dependency map, and structured incident schema.
- **[emergency-mi-kb-sync](emergency-mi-kb-sync/SKILL.md)**: Maintain the incident KB — upload resolved incidents and NICE CXone Help Center pages so the emergency-mi-matcher has accurate historical data to work with. Use after resolving an incident or when refreshing Help Center content.
- **[trc-analysis](trc-analysis/SKILL.md)**: Parse and analyze CXone Studio TRC (contact trace) binary files to reconstruct script execution — extracts action flow, ASKCALLER_DIGITAL timeout, branch taken, variable snapshot, and rich message payload. Use when a `.TRC` artifact is attached to a support swarm or customer issue.

### Memory & Knowledge Management
- **[memory-long-term-management](memory-long-term-management/SKILL.md)**: Use Chroma MCP to maintain Claude's long-term institutional memory, including learnings from code reviews, work history documentation, and temporary information storage with proper categorization and metadata management.
- **[knowledge-base-research](knowledge-base-research/SKILL.md)**: Research institutional knowledge using ChromaDB, Confluence, and git history to answer documentation, architecture, and expert identification questions. Provides comprehensive workflows for "How does X work?" and "Who is the expert in Y?" questions.
- **[use-cxone-knowledge-base](use-cxone-knowledge-base/skill.md)**: Interact with dx-knowledge-base using the cxone-kb CLI tool for CRUD operations on knowledge entries. Supports local and CI environments with semantic search, filtering, and collection management.

### Notifications & Communication
- **[send-message-to-teams](send-message-to-teams/SKILL.md)**: Send notifications to Microsoft Teams channels with support for @mentions, markdown formatting, and code blocks with syntax highlighting. Used for alerting developers, sharing status updates, and sending automated notifications from local environment or CI/CD pipelines.
- **[detailed-current-sprint-report](detailed-current-sprint-report/SKILL.md)**: Generate a detailed HTML sprint report for any Jira team. Fetches active sprint issues, computes progress, velocity, days-in-status, on-track prediction, assignee breakdown, concerning issues, wins, and blocked items. Optionally adds delta analysis (what changed in the last N days) and PR throughput from GitHub. Saves the report to `tmp/sprint-reports/<sprint-number>/<dateTime>/`. Accepts `team_name`, `detailed` (default: true), and `days_back` (default: 3).
- **[release-report](release-report/SKILL.md)**: Generate a visual HTML release report for a Jira team. Shows pie charts (epic and bug status), a Release Overview panel (Release Plan with commitment types, scope at/after IP week, and a Planning Health sub-section with scope creep % and commitment deviation %; Release Progress with completion % and risk signals), sprint progression cards, mid-release replanning table, commitment type deviation table, scope creep table, epic details table, bug detail tables, and alerts. Release history bar chart compares story points across the last 3 releases. Versioned snapshots saved under `tmp/release-reports/<version>/<YYYY-MM-DD>/`. Accepts `team_name`, `version` (e.g. `26.2`), and `overdue_days` (default: 43).

### GitHub & Code Review
- **[dev-code-review](dev-code-review/SKILL.md)**: Adversarial two-pass code review — Pass 1 reviews adversarially (correctness, security, guidelines, design), Pass 2 validates/challenges each finding. Surviving findings are categorized MUST_FIX / SHOULD_FIX / OPTIONAL, confirmed with user, then posted as inline GitHub comments and a final verdict.
- **[dev-code-review-ci](dev-code-review-ci/SKILL.md)**: Autonomous CI variant of dev-code-review for GitHub Actions — same adversarial two-pass methodology but fully autonomous (no confirmations), includes Copilot comment assessment with thread replies, and posts everything at the end (inline review + Copilot replies + summary).
- **[dev-fix-pr-comments](dev-fix-pr-comments/SKILL.md)**: Read unresolved PR review comments, classify each as code-fix or reply-only, present an action plan for approval, fix code inline, show diff for review, commit, and reply to all threads.
- **[github-pr-comment-analysis](github-pr-comment-analysis/SKILL.md)**: Efficiently analyze GitHub pull request review comments to extract context-specific technical insights and reviewer patterns while optimizing token usage.
- **[github-issue-comments-reading](github-issue-comments-reading/SKILL.md)**: Read and analyze GitHub issue comments using authenticated GitHub CLI API access for interactive patterns, comment monitoring, and issue analysis.
- **[github-pr-comments-reading](github-pr-comments-reading/SKILL.md)**: Read and analyze GitHub pull request comments using authenticated GitHub CLI API access, supporting both general PR comments and review-specific comments.

### CI & Automation
- **[ci-claude-interactive-pattern](ci-claude-interactive-pattern/SKILL.md)**: Complete protocol for CI Claude to ask users for missing information and wait for responses in GitHub Actions environment, including mandatory template, 3-check wait pattern, and response handling.
- **[ci-sleep-command](ci-sleep-command/SKILL.md)**: Proper usage of sleep command in GitHub Actions runner environment with timeout considerations, including safe duration limits and best practices for waiting in CI contexts.
- **[github-actions-run-locally](github-actions-run-locally/SKILL.md)**: Run and test GitHub Actions workflows locally using nektos/act with Docker containers. Covers events, secrets, runner images, matrix selection, offline mode, skipping jobs/steps, and troubleshooting common issues.

### MCP & Infrastructure Management
- **[mcp-server-upgrade-validation](mcp-server-upgrade-validation/SKILL.md)**: Systematic validation of MCP server tool references across all documentation, skills, agents, and configuration files to ensure compatibility after MCP server upgrades. Essential for maintaining repository integrity when upgrading MCP servers.
- **[infra-add-microservice-to-pipeline](infra-add-microservice-to-pipeline/skill.md)**: Comprehensive guide for adding new microservices to the Digital Engagement deployment pipeline, covering all required changes across docker, infra-ci, infra-ansible, and infra-terraform repositories with naming conventions, file templates, and environment-specific configurations.
- **[infra-cell-deployment-workflow](infra-cell-deployment-workflow/SKILL.md)** ⭐ **PRIMARY**: Complete end-to-end workflow for creating, configuring, and deploying a new cell in the infrastructure. Covers infra-terraform resource generation, infra-ansible configuration, infra-ci Jenkins job setup, detailed two-phase deployment process, and verification steps. **Use this skill for all cell deployment tasks** (supersedes `infra-terraform-add-cell`).
- **[infra-dfi-eks-deployment](infra-dfi-eks-deployment/SKILL.md)**: Generate and manage Helm values configuration for deploying DFI (Digital First Infrastructure) applications to EKS clusters in new regions. Covers digibeat, digimiddleware, and digipro deployment with environment-specific values, service discovery patterns, and ECR repository configuration.
- **[infra-new-region-deployment](infra-new-region-deployment/SKILL.md)**: Orchestrates deployment of Digital First Omnichannel (DFO) to a new AWS region by tracking JIRA tickets and coordinating phases from Preparations through DevOps Verification. Requires Confluence environment details, JIRA Epic, and deployment checklist URLs.

### Infrastructure & IAM
- **[service-role-iam-permission-update](service-role-iam-permission-update/skill.md)**: Add AWS IAM permissions to service roles (platform, channel-integrations, etc.) in both infra-iam-service-roles (legacy) and cicd-iam-service-roles (IC environments) repositories. Includes critical branching requirements for cicd repo (pre-prod-digital-engagement), Spacelift deployment process, and DX DevOps coordination.

### System Administration & User Management
- **[setup-sandbox](setup-sandbox/SKILL.md)**: Check and configure prerequisites for Claude Code's native sandbox (Seatbelt on macOS, bubblewrap + socat on Linux). Detects installation status, AppArmor restrictions, user namespace support, and provides automated troubleshooting guidance.
- **[setup-acl-sandbox](setup-acl-sandbox/SKILL.md)**: Configure ACL-based sandbox for Claude Code to safely use `--dangerouslyDisableSandbox` flag. Creates OS-level security perimeter using Linux ACLs with dedicated `claude-code` user, preserving file ownership while restricting filesystem access to specified directories only.
- **[setup-acl-sandbox-macos](setup-acl-sandbox-macos/SKILL.md)**: Configure ACL-based sandbox for Claude Code on macOS using `chmod +a` ACLs, `dscl`/`dseditgroup` user management, and macOS-specific paths. Same security model as the Linux version — creates a hidden `claude-code` system user with ACL-based access to only specified directories.
- **[office-user-password-change](office-user-password-change/SKILL.md)**: Change user passwords in Office environments using Chrome DevTools MCP with support for all Digital environments (DEV, TEST, STAGING, PROD). Includes automated environment discovery, user verification, and context-safe operations to avoid loading large employee tables.

## How Skills Work

Skills are automatically discovered by Claude Code when:
1. **Directory structure**: Each skill has its own directory with a `SKILL.md` file
2. **YAML frontmatter**: Contains `name`, `description`, `when_to_use`, and `allowed-tools`
3. **Tool permissions**: Comma-separated list of allowed tools for security
4. **Discovery mechanism**: Claude automatically determines when to use each skill

## Skill Management

### Creating New Skills
- **[create-new-skill](create-new-skill/SKILL.md)**: Guided workflow for creating well-structured skills with proper scope, ideal length (70-120 lines), comprehensive examples, and PR references for code change patterns. Ensures skills are whitelisted in .gitignore, documented in SKILLS.md, and discoverable by Claude.

### Adding New Global Skills
1. Create new directory: `.claude/skills/skill-name/` (the physical location of all skills)
2. Add `SKILL.md` with proper YAML frontmatter
3. **IMPORTANT**: Add the new skill directory to `.claude/skills/.gitignore` whitelist (e.g., `!skill-name/`)
4. Include comprehensive instructions and examples
5. Test the skill functionality

**Sandbox Note**: The `.claude/skills` directory is in the sandbox's `denyWithinAllow` list. When creating skill files, use `dangerouslyDisableSandbox: true` on Bash/Write tool calls — the "Read-only file system" error is expected. The top-level `skills/` is a convenience symlink to `.claude/skills/`; both paths are sandbox-restricted. Repository-specific skills are handled automatically by the aggregation script and don't need to be added to .gitignore.

### Repository Skills
1. Create skills in repository: `<repo>/skills/skill-name/`
2. Run aggregation script: `scripts/update-repository-skills.sh`
3. Skills appear as `<repo-name>-<skill-name>` in global directory

### Updating Skills
1. Edit the `SKILL.md` file directly
2. Skills are automatically reloaded by Claude Code
3. Test functionality after changes

## Best Practices

- **Single responsibility**: Each skill should focus on one specific capability
- **Clear descriptions**: Help Claude understand when to use the skill
- **Tool restrictions**: Only include necessary tools in `allowed-tools`
- **Comprehensive content**: Include examples, patterns, and troubleshooting
- **Repository context**: Use repository-specific skills for specialized workflows
