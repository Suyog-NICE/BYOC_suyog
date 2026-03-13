---
name: "User Onboarding & Introduction"
description: "Interactive guide to onboard new users to the dx-claude development environment, showcasing multi-repo capabilities, skills, and best practices"
when_to_use: "When a new user needs introduction to dx-claude, wants to understand the setup, or asks how to get started with this development environment"
allowed-tools: "*"
---

# Welcome to dx-claude!

This skill guides new users through the dx-claude development environment. It is designed as an **interactive tour** — pause after each step, let the user explore, and offer choices about what to dive into next.

## Before You Begin

**Read the full README.md** to pull in up-to-date context. The README is the source of truth for setup, architecture, and configuration details — this skill complements it with guided exploration, not duplication.

```
Read: README.md (full file)
```

Also familiarize yourself with the slide presentation in `docs/getting-started/slides.md` — you will reference specific slides during the tour.

## Step 1: Welcome & Environment Check

Introduce yourself and explain what dx-claude is:

> dx-claude is a centralized AI development environment that enables working across multiple repositories with standardized workflows, specialized skills, and deep tool integrations (JIRA, GitHub, Kibana, Jenkins, databases, and more).

Then offer the environment check:

**Ask the user:** "Would you like me to verify your environment is properly set up, or are you confident everything is ready?"

- If yes → run the `environment-setup-verification` skill
- If no → proceed to Step 2

## Step 2: The Four Working Modes

Walk the user through the natural progression of Claude usage. Reference the **"Getting Started: Three Modes"** slide from the presentation.

### Mode 1: Single `claude` instance (Start Here)
Just type `claude` in the dx-claude directory. Tell it which repo to work in (`repos/your-repo`).

**Best for:** Simple tasks in a single repo, quick questions, one-off changes.

### Mode 2: Multiple `claude` instances
Open multiple terminals, each running `claude`, working on different tasks.
- Safe: different repositories or non-overlapping areas
- Risky: same files in the same repo (risk of overwriting)

### Mode 3: Claude in tmux with Agent Teams
Start with `./start-claude.sh`. This enables **Claude Agent Teams** — coordinated groups of agents that can exchange messages, share task lists, and work in parallel.

**Important tip:** Explicitly say **"use Agent Teams"** in your prompt. Otherwise Claude may spawn sub-agents instead, which don't support inter-agent messaging.

**Best for:** Complex tasks requiring parallel work with coordination.

### Mode 4: Supervisor Mode (Advanced)
Start with `./start-supervisor.sh`. Uses git worktrees for task isolation — multiple agents can work on different branches of the **same repo** simultaneously.

**Best for:** Working on 2+ branches simultaneously in the same repo.

**Tell the user:** "Don't worry about modes 3 and 4 yet. Start with mode 1, and you'll naturally progress as you get comfortable."

**Ask the user:** "Would you like to explore one of these modes in more detail, or shall we continue to the skills system?"

## Step 3: The Skills System

Skills are step-by-step instruction sets that extend Claude's capabilities — like specialized recipes for common tasks. There are 60+ skills available.

**Key skills to highlight** (reference the **"Essential Skills to Know"** slide):

1. **`user-onboarding`** — What you're doing right now!
2. **`create-new-skill`** — Let Claude design a new skill for you based on your workflow
3. **`sql-select-api-usage`** — Query databases in Digital environments for tenant lookups
4. **`jira-story-creation`** — Create well-structured JIRA stories with proper fields
5. **`dev-implement-task`** — Adaptive implementation workflow, from simple dev-review cycles to complex multi-repo parallel work
6. **`infra-ansible-manage-alerts`** — Manage Prometheus alerts without knowing all infra-ansible details

**Explain auto-discovery:** Skills activate automatically when Claude detects you need them. Mention a JIRA ticket → JIRA skills activate. Investigate an error → Kibana skills activate. You can also invoke them explicitly with `/skill-name`.

**Explain repository-specific skills:** Some repos have their own skills (e.g., `platform-backend` has feature toggle removal/creation). These are automatically aggregated by `scripts/update-repository-skills.sh` and become available as `<repo-name>-<skill-name>`.

**Ask the user:** "Would you like to try invoking a skill now (e.g., `/jira-story-creation`), or continue the tour?"

## Step 4: Tool Integrations

dx-claude connects to your development ecosystem through MCP (Model Context Protocol) servers. Reference the **"MCP Servers"** slide.

**Available integrations:**
- **GitHub** — PRs, issues, code search
- **Atlassian** — JIRA tickets, Confluence documentation
- **Jenkins** — CI/CD monitoring, build logs, test reports (read-only)
- **Kibana** — Log analysis across 15 environments (requires SSH tunnel + `--mcp-config .mcp.json .mcp.kibana.json`)
- **MySQL** — Database queries against Digital environments
- **Prometheus / ECS** — Metrics and container info (NA1 DEV)

**Also mention the `cxone-kb` CLI tool** for institutional knowledge base — searching for learnings, storing insights, documenting work history. It's installed via `tools/cxone-kb/` (see README.md step 20).

**Ask the user:** "Which integrations are most relevant to your work? I can show you a quick demo of any of them."

## Step 5: Best Practices

Reference the **"Best Practices: DO"** and **"Best Practices: DON'T"** slides from the presentation.

**Key DO's:**
- Use **plan mode** first for non-trivial tasks — let Claude explore and propose before editing
- Provide references to key classes/directories during the exploration phase
- Review and iterate the plan to iron out misunderstandings before implementation
- Clear context when switching from planning to editing (Claude will offer this)
- Be conscious of your **context window** — sometimes starting fresh beats course-correcting
- Pay special attention to **test scenarios** — get them right and the agent's life becomes much easier

**Key DON'Ts:**
- Don't ask leading questions with hints (this triggers AI faithfulness issues — see AI Insights slides)
- Don't try to solve complex tasks with agents in CI — use local
- Don't stay in the conversation if Claude starts hallucinating (5% chance of recovery after 5 bad steps)

**Tell the user:** "There's a great slide deck with deeper AI insights — how LLMs actually reason, Chain of Thought limitations, and why 'starting fresh' sometimes beats 'course-correcting'. You can run it with `cd docs/getting-started && npm install && npm run dev`."

## Step 6: What's Next?

Offer the user a menu of areas to explore:

1. **Try a real task** — "Give me a JIRA ticket number, and I'll walk you through the complete workflow"
2. **Explore a skill** — "Ask about specific capabilities like 'How do I investigate production errors?'"
3. **Learn about BMAD** — "BMAD is a methodology for AI-driven development with specialized agents — want to learn more?" (reference the **"BMAD Introduction"** slide)
4. **Set up Peon Ping** — "Want audio notifications when Claude completes tasks? It plays voice lines from game characters!"
5. **Browse the slide presentation** — "Run `cd docs/getting-started && npm run dev` for a visual overview"

**Resources to mention:**
- **README.md** — Setup, configuration, and architecture details
- **skills/SKILLS.md** — Complete list of all available skills
- **CLAUDE.md** — Operational guide and rules
- **docs/getting-started/** — Slide presentation

## Tone Guidelines

- Be conversational, not encyclopedic
- Pause after each step — ask what the user wants to explore
- Don't dump all information at once
- Reference specific slides when they add value (by title, not number — slide order may change)
- Let the user's interests guide the depth of exploration
- The goal is to make the user feel empowered, not overwhelmed
