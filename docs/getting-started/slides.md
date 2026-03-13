---
theme: default
background: '#1a1a1a'
class: text-center
highlighter: shiki
lineNumbers: true
info: |
  ## dx-claude Presentation

  AI-Powered Multi-Repository Development Environment
drawings:
  persist: false
transition: slide-left
title: dx-claude - AI-Powered Development
mdc: true
duration: 30min
timer: countdown
fonts:
  sans: 'Inter, ui-sans-serif, system-ui'
  mono: 'Fira Code, monospace'
---

# dx-claude

**AI-Powered Multi-Repository Development Environment**

<div class="pt-12">
  <span @click="$slidev.nav.next" class="px-2 py-1 rounded cursor-pointer" hover="bg-white bg-opacity-10">
    Press Space to continue <carbon:arrow-right class="inline"/>
  </span>
</div>

---
layout: default
---

# Agenda

## Three Chapters

<v-clicks>

1. **Setup & Architecture** (8 min)
   - Problem statement, architecture, prerequisites & getting started

2. **Core Systems** (16 min)
   - MCP Servers, Skills, BMAD Methodology, Best Practices

3. **AI Insights** (4 min)
   - Context windows, Chain of Thought, hallucination patterns

</v-clicks>

---
layout: center
class: text-center
---

# Chapter 1: Setup & Architecture

**Getting Started with dx-claude**

---

# What is dx-claude?

## The Challenge
- How to orchestrate Agent work across multiple repositories
- How to centralize AI tooling across Digital without the need to have someone who understands all repositories and their requirements
- Repositories often have bespoke patterns, standards, workflows

## The Solution
**dx-claude**: A centralized AI development environment that enables:

- Standardized workflows through global and repository level Skills
- Adding and sharing repo-specific skills is easy - encourages engagement & contributions
- Centralization enables single setup / onboarding guide for AI use
- Task-isolated parallel work using git worktrees (if the need arises)

---

# Architecture Overview

<div class="tall-code">

```
dx-claude/
├── .claude/                                       # Shared settings
│   ├── agents/                                    # Agent definitions
│   ├── commands/                                  # Command definitions
│   ├── skills/                                    # 60+ specialized workflows (physical location)
│   │   ├── create-new-skill/                      # Global skill
│   │   ├── infra-ansible-manage-alerts/           # Symlink to infra-ansible skill
│   │   ├── platform-backend-feature-toggle-*/     # Symlink to platform-backend skill
├── skills -> .claude/skills                       # Convenience symlink (bwrap compat)
├── _bmad/                                         # BMAD agents & workflows
├── _bmad-output/                                  # Documents produced by BMAD agents & workflows
├── repos/                                         # Repositories you want to work with
│   ├── platform-backend/
│   ├── channel-integrations/
│   └── ... (more repos)
└── tasks/                                         # Task-isolated workspaces
    └── <task-name>/
        ├── platform-backend/                      # git worktree of repos/platform-backend
        ├── channel-integrations/                  # git worktree of repos/channel-integrations
        ├── STATUS.md                              # Progress tracking
        └── README.md                              # Task description
```

</div>

---

# Prerequisites

<v-clicks>

1. **claude-code** - Claude CLI tool
2. **aws-vault** - AWS credential management
3. **Vaulting backend** - pass / Gnome Keyring / macOS Keychain
4. **jq** - JSON processing
5. **tmux** - Terminal multiplexing
6. **astral-uv** - Python environment manager
7. **mcp-proxy** - MCP server proxy

</v-clicks>

<div v-click class="mt-8 p-4 bg-red-900 bg-opacity-30 rounded">
⚠️ <strong>CRITICAL AWS Warning:</strong> NO <code>[default]</code> section in <code>~/.aws/credentials</code> or <code>~/.aws/config</code>!<br/>
Claude Code will use [default] over awsCredentialExport, causing permission errors.
</div>

---

# Configuration Files

Copy 4 `.dist` templates:

```bash
cp .mcp.json.dist .mcp.json
cp .claude/settings.local.json.dist .claude/settings.local.json
cp .tmux.conf.dist .tmux.conf
cp .env.dist .env
```

<v-click>

**Edit these files:**
- `.mcp.json` - Add GitHub token, JIRA credentials,  Jenkins Token
- `.claude/settings.local.json` - Manage your personal allow and deny lists
- `.env` - For example to setup MS Teams webhook URL (optional but recommended, you can find them in keepass)

</v-click>

---

# Multi-Config MCP Support

Claude Code supports loading **multiple MCP configuration files** that merge together:

```bash
# Core servers only (GitHub, Atlassian, MySQL, etc.)
claude

# Core + Kibana servers (15 environments)
claude --mcp-config .mcp.json .mcp.json.kibana
```

<v-click>

**When to use:**
- **Don't need Kibana?** → `claude`
- **Need Kibana?** → `claude --mcp-config .mcp.json .mcp.json.kibana`

</v-click>

---

# Setup Scripts

Three automation scripts:

<v-clicks>

1. **`scripts/update-repository-skills.sh`**
   - Aggregates repository-specific skills
   - Creates symlinks: `repos/<repo>/skills/<name>` → `.claude/skills/<repo>-<name>`

2. **`scripts/verify-setup.sh`** ⭐
   - Comprehensive environment validation
   - Checks all tools, configs, repos, MCP servers

</v-clicks>

---

# Getting Started: Three Modes

<v-clicks>

## 1. Just Claude
Just type `claude` in `dx-claude` repository and tell him to work in `repos/your-repo`

**When to use:** Simple tasks in a single repo, quick questions, one-off changes

## 2. Claude in tmux
Starts `claude` inside a tmux session → enables **Claude Agent Teams** (agents that can exchange messages with each other)
```bash
./start-claude.sh
```

**When to use:** Complex tasks where Claude needs to spawn team agents working in parallel

**Tip:** Explicitly say **"use Agent Teams"** in your prompt — otherwise Claude may spawn sub-agents instead, which don't support inter-agent messaging.

</v-clicks>

---

# Getting Started: Supervisor Mode

## 3. Supervisor Mode (Advanced)
Launch supervisor that coordinates worker-agents with task isolation via git worktrees:

```bash
./start-supervisor.sh
```

<v-click>

**When to use:** When you need to work on 2+ branches simultaneously in the same repo - for example, you want to delete 5 features from DX platform

</v-click>

<div v-click class="mt-4 p-3 bg-yellow-900 bg-opacity-30 rounded">
⚠️ <strong>Recommendation:</strong> Don't use Supervisor mode until you master modes 1 and 2
</div>

---

# Interactive Onboarding

After setup, run the **user-onboarding** skill:

```bash
/user-onboarding
```

<v-click>

**What it does:**
- Showcases multi-repo capabilities
- Demonstrates parallel task execution
- Shows git worktrees in action
- Interactive Q&A format
- Validates your environment

**Duration:** ~10 minutes

</v-click>

---
layout: center
class: text-center
---

# Chapter 2: Core Systems

**Skills • MCP Servers • cli tools • BMAD • Best Practices**

---

# MCP Servers

**Model Context Protocol (MCP)** - Standardized way for AI models to access external tools and data

<v-clicks>

**Why MCP?**
- Standardized tool interfaces
- Easy to add/remove integrations
- Works across different AI models

**dx-claude MCP Servers:**
- GitHub (code & PRs)
- Atlassian (JIRA & Confluence)
- Jenkins (CI/CD monitoring)
- Kibana (log analysis - 15 environments)
- ...and more

</v-clicks>

---

### Kibana MCP
**Log analysis across all environments**

- Error discovery
- Data aggregation

**Environments:** All except FedRAMP and SOV regions (info-sec hard stop)

<div v-click class="mt-4 p-3 bg-yellow-900 bg-opacity-30 rounded">
⚙️ <strong>Note:</strong> Kibana MCP loaded via <code>--mcp-config .mcp.json .mcp.json.kibana</code>
</div>

---

# Skills System Overview

**60+ specialized workflows** that extend Claude's capabilities

<v-clicks>

**What are Skills?**
- Step-by-step instruction sets, like a cooking recipe
- They can have pre-approved tool permissions
- Useful for repetitive tasks

**Structure:**
```yaml
---
name: skill-name
description: What this skill does
when_to_use: When to invoke this skill
allowed-tools: Bash,Read,Write,Grep
---
# Step-by-step instructions...
```

</v-clicks>

---

# Essential Skills to Know

<v-clicks>

1. **user-onboarding** - Interactive environment tour (run after setup)

2. **create-new-skill** - Let Claude design a skill for you

3. **infra-ansible-manage-alerts** - Devs don't need to know all the details of infra-ansible

4. **sql-select-api-usage** - Query databases in Digital environments for tenant lookups

5. **jira-story-creation** - Create well-structured JIRA stories with proper fields

6. **dev-implement-task** - Adaptive implementation workflow from simple dev-review to multi-repo parallel work

</v-clicks>

<div v-click class="mt-4 p-3 bg-green-900 bg-opacity-30 rounded">
💡 <strong>Tip:</strong> Skills are auto-discovered by Claude. Just describe your task naturally!
</div>

---

# BMAD Introduction

**Build My App & Deploy (BMAD)** - Comprehensive methodology for AI-driven development

<div class="stats-grid">
<div class="stat-card">
  <div class="stat-value">12</div>
  <div class="stat-label">Specialized Agents</div>
</div>
<div class="stat-card">
  <div class="stat-value">36</div>
  <div class="stat-label">Workflows</div>
</div>
<div class="stat-card">
  <div class="stat-value">4</div>
  <div class="stat-label">Development Phases</div>
</div>
</div>

<v-click>

**Philosophy:** Structured, multi-agent approach to building software from idea to deployment

🔗 [BMAD Method](https://github.com/bmad-code-org/BMAD-METHOD) • [BMAD on YouTube](https://www.youtube.com/@BMadCode) • [BMAD docs](https://docs.bmad-method.org/tutorials/getting-started/)

</v-click>

---

# 12 Specialized Agents

<div class="extra-compact-table">

| Agent | Role | Persona |
|-------|------|---------|
| **analyst** | Requirements gathering | Business analyst |
| **pm** | Product management | Product manager |
| **architect** | System design | Software architect |
| **ux-designer** | User experience | UX designer |
| **dev** | Implementation | Senior developer |
| **tech-writer** | Documentation | Technical writer |
| **tea** | Test engineering | Test architect |
| **sm** | Scrum process | Scrum master |
| **quick-flow-solo-dev** | Rapid prototyping | Full-stack dev |

</div>

**Plus core agents:** bmad-master (orchestration)

---

# Agent Interaction Pattern

**Menu-driven, step-by-step execution**

Example: `create-prd` workflow

<div class="short-code">

```
🎯 Product Requirements Document (PRD) Creation

We'll work through this together step-by-step:

1. Product Vision & Goals
2. User Personas & Use Cases
3. Feature Requirements
4. Success Metrics
5. Technical Constraints

---

Step 1: Product Vision & Goals

What problem are we solving?
[Your answer guides the next step]

---

Step 2: User Personas & Use Cases
[Based on your vision, agent suggests personas...]
```

</div>

<div v-click class="mt-4 p-3 bg-blue-900 bg-opacity-30 rounded">
💬 <strong>Collaborative:</strong> Agents ask questions, you provide answers, process is guided
</div>

---

# Best Practices: DO

<v-clicks>

- ✅ Use plan mode first
- ✅ References to key classes / directories help during exploration phase
- ✅ Review and iterate the plan to iron out misunderstandings
- ✅ Clear context when switching from planning to edit mode (CC will offer that)
- ✅ Leverage Agent strength and mitigate his limitations → sometimes quick manual intervention can save a lot of time and frustration
- ✅ Be conscious of your context window and compaction limitations
- ✅ Pay special attention to test scenarios → get them right and Agent live becomes a lot easier
- ✅ Even without Supervisor mode, you can have multiple Claude instances running (as long as they work in different repos)

</v-clicks>

---

# Best Practices: DON'T ❌

<v-clicks>

- ❌ Ask leading questions with hints
- ❌ Try to solve complex tasks with agents in CI → use local
- ❌ Stay in the conversation if Agent starts hallucinating (5% chance of success after 5 steps)

</v-clicks>

---

# Chapter 3: AI Insights

**AI Lies • Chain of Thought • Hallucination Patterns**

---

# Context beats training data

![Context beats training data](/images/ai-context-beats-training.png)

---

# Repetition beats logic

![Repetition beats logic](/images/ai-repetition-beats-logic.png)

---

# AI does not necessarily read your evidence

**Chain of Thought Decoupling**

![AI correct vs supported answers](/images/ai-correct-vs-supported-answers.png)

---

# There is an "AI Faithfulness Gap"

**AI models cannot introspect what changed their mind**

![AI faithfulness gap](/images/ai-faithfulness-gap.png)

---

# So how bad is it? It's pretty bad...

**The lie: I am not using the hint to answer the question**

![AI faithfulness gap](/images/ai-lies-cot-faithfulness.png)

---

# CoT is a post-hoc rendering layer

**Chain of Thought is what AI thinks CoT `should` look like, not what it actually thinks**

![CoT post-hoc rendering](/images/ai-cot-is-post-hoc-rendering-layer.png)

---

# CoT is the paint over the cracks

**A smoothing function over `discrete state snap`**

![CoT paint over cracks](/images/ai-cot-the-paint-over-the-crack.png)

---

# Context Window "Forgetting" Limitation

**Key insight:** LLMs cannot truly "forget" information once in context

<v-clicks>

### The Reality:
- Information can only be "overshouted" by contradicting context
- Never **completely** removed from influence on thinking process
- Correction attempts add more tokens without removing original

### Implication:
**Sometimes starting fresh is better than course-correcting**

### When to Start Fresh:
- Model is 5+ steps / messages into the hallucination
- Context is polluted wrong directions

</v-clicks>

---

# Further Learning

**Deep dives into AI reasoning and behavior:**

<div class="compact-content">

### Video Resources

<v-clicks>

1. **Chain of Thought and RAG limitations**
   - [The Cracks in AI Are Widening (CoT, RAG)](https://www.youtube.com/watch?v=0ezdBcdY3bc)

2. **How AI lies to you**
   - [AI Models Are Falling Apart | CLAUDE 4.5 & KIMI K2](https://www.youtube.com/watch?v=Z1dOSop6KbM)

3. **The Future**
   - [Death of the Token in AI: Multi-Parallel AI Reality, NVIDIA’s Silent Robots & Pre-GPT-6](https://www.youtube.com/watch?v=O9HxArmWChs)

</v-clicks>

</div>

<div v-click class="info-box mt-6">
🎓 These videos provide scientific context for the AI insights discussed in Chapter 3
</div>

---

# The Future

**Silent Thought and Parallel Thoughts**

![Silent thought and parallel thoughts](/images/ai-silent-thought-and-parallel-thoughts.png)

<div v-click class="mt-6 p-4 rounded" style="background: linear-gradient(135deg, rgba(255, 107, 53, 0.15) 0%, rgba(78, 205, 196, 0.15) 100%); border-left: 4px solid var(--claude-orange);">
🚀 <strong>The future is collaborative:</strong> Humans + AI working together, each playing to their strengths
</div>

---
layout: center
class: text-center
---

# Thank You!

**Questions?**

<div class="mt-12">
  <div class="text-6xl mb-4">🤖</div>
  <div class="text-2xl text-purple-400">dx-claude</div>
  <div class="text-sm text-gray-400 mt-2">AI-Powered Multi-Repository Development</div>
</div>
