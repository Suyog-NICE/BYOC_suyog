---
name: "User Onboarding & Introduction"
description: "Interactive guide to onboard new users to the dx-claude development environment, showcasing powerful multi-repo and parallel task capabilities"
when_to_use: "When a new user needs introduction to dx-claude, wants to understand the setup, or asks how to get started with this development environment"
allowed-tools: "*"
---

# Welcome to dx-claude! 🚀

This is a development environment that extends Claude with capabilities for working across multiple repositories, managing parallel tasks, and integrating with your existing development tools. It's designed to improve workflows that typically require juggling multiple terminals, contexts, and manual coordination.

## Key Capabilities

Here are the main improvements this setup provides over typical development workflows:

### 🔄 **Cross-Repository Stories**
When working on features that require changes across multiple repositories:
- `platform-backend` (API changes)
- `platform-domain-types` (schema updates)
- `infra-terraform` (infrastructure adjustments)

Instead of managing separate terminals and contexts, this environment provides:
- Coordinated changes across all repos in one workspace
- Consistent file handling between related repositories
- Pull requests that can reference each other
- Single context for the entire story

### ⚡ **Parallel Task Execution**
For working on multiple JIRA tickets simultaneously, the supervisor mode:
- Manages multiple worker Claude instances, each focused on different tasks
- Tracks progress across parallel workstreams
- Handles task dependencies and coordination
- Provides consolidated reporting on active work

### 🧠 **Institutional Memory**
The Chroma MCP integration stores learnings and context across sessions:
- Solutions and insights from previous work
- Code review patterns and best practices
- Session context that persists between conversations
- Searchable knowledge base for the team

### 🔍 **Tool Integration**
Direct integration with development and operations tools:
- JIRA tickets and Confluence documentation
- GitHub repositories and pull requests
- Kibana logs and Prometheus metrics
- Database queries and infrastructure components

## Getting Started

This walkthrough covers the essential concepts and workflows. It typically takes 5-10 minutes, but you can dive deeper into any topic that interests you.

### Step 1: Environment Check

First, let's verify your environment is properly set up. Instead of doing manual checks, we have a dedicated skill for comprehensive environment verification.

**Would you like me to run a complete environment setup verification?**

This automated check will verify:
- **Tool installations**: claude-code, aws-vault, jq, tmux, uv, mcp-proxy
- **Configuration files**: .mcp.json, .claude/settings.local.json, /etc/hosts
- **Repository setup**: Cloned repositories in repos/ directory
- **MCP integrations**: GitHub, Atlassian, and dx-claude MCP servers
- **Git configuration**: User settings and SSH keys
- **AWS setup**: aws-vault profiles (optional)

The verification includes both automated checks and troubleshooting guidance for any issues found.

**To run the verification, just ask:** "Run environment setup verification" or "Check my environment setup"

**Alternatively, if you're confident your setup is complete,** we can proceed directly to exploring the task-based architecture and capabilities.

### Step 2: Understanding the Task-Based Architecture

The key insight here is **isolation**. Each task gets its own complete workspace:

```
tasks/
└── DE-123456/                    # Your JIRA ticket
    ├── README.md                 # Task context and JIRA details
    ├── STATUS.md                 # Your implementation plan and progress
    ├── platform-backend/         # Git worktree - independent branch
    ├── platform-domain-types/    # Git worktree - independent branch
    └── ... (other repos as needed)
```

**Why this matters:**
- Multiple people can work on different tasks simultaneously
- Each task can be on different branches without conflicts
- You can pause one task and immediately switch to another
- No more "stashing changes" or branch juggling

### Step 3: Your First Task (Demo)

Let's walk through creating a simple task. Don't worry - we won't make any permanent changes, just show you the flow.

**I'll demonstrate by:**
1. Creating a demo task directory
2. Setting up git worktrees
3. Showing you the STATUS.md workflow
4. Explaining how to work across multiple repositories

Would you like me to create a demo task called "onboarding-demo" to show you this process?

### Step 4: The Skills System

You've just activated one skill - this onboarding guide! But there are many more specialized capabilities available:

- **JIRA Integration**: Create stories, update tickets, manage workflows
- **Kibana Analysis**: Investigate production issues, analyze logs, discover error patterns
- **Memory Management**: Store and retrieve institutional knowledge
- **Feature Toggle Removal**: Automated cleanup of deprecated feature flags
- **GitHub Workflows**: PR analysis, code reviews, repository management

**Skills automatically activate** when Claude detects you need them. For example:
- Mention a JIRA ticket → JIRA skills activate
- Investigate an error → Kibana skills activate
- Need to remove a feature toggle → Specialized removal skills activate

### Step 5: Working Modes

You have several ways to work with this environment:

#### 🎯 **Direct Mode** (What you're doing now)
- Start Claude directly in the main directory
- Good for exploration, learning, and simple tasks

#### 👥 **Supervisor Mode**
- Launch with `./start-supervisor.sh`
- Claude acts as a supervisor, managing multiple parallel tasks
- Can spawn worker Claudes for different JIRA tickets
- Provides unified oversight and coordination

#### 🔄 **Recovery Mode**
- Launch with `./start-supervisor-and-recover-session.sh`
- Automatically resumes previous work
- Reconstructs context from STATUS.md files
- Perfect for continuing complex multi-session work

### Step 6: Best Practices (Quick Version)

**Git Workflow:**
- Always rebase instead of merge (`git rebase origin/master`)
- Use `git -C repo-name` for information gathering
- Only `cd` into repos when doing heavy work

**Task Management:**
- Keep STATUS.md updated with your progress
- Use clear, descriptive commit messages
- Create PRs with the specified format

**Resource Management:**
- Use `/cost` to monitor session expenses
- Clean up completed tasks with `scripts/remove-task.sh`
- Store learnings in long-term memory for future benefit

## What's Next? 🚀

You now understand the core concepts! Here are your next steps:

### Immediate Actions:
1. **Verify your setup**: Run "Check my environment setup" for comprehensive verification
2. **Try a real task**: Give me a JIRA ticket number, and I'll walk you through the complete workflow
3. **Explore skills**: Ask about specific capabilities like "How do I investigate production errors?"
4. **Set up parallel work**: Want to see the supervisor mode in action?

### Learning Path:
1. **Start simple**: Single-repo tasks to get comfortable
2. **Progress to complex**: Cross-repo stories and dependencies
3. **Master advanced**: Parallel task management and institutional memory

### Resources:
- **CLAUDE.md**: Complete operational guide
- **skills/SKILLS.md**: All available specialized capabilities
- **README.md**: Setup and configuration details
- **Repository-specific skills**: Check each repo's `.claude/skills/` directory

## Available Support

I can assist with workflows in this environment by:

- Guiding you through specific processes
- Explaining concepts in detail when needed
- Handling technical implementation details
- Learning from our work to improve future sessions

**To get started:**
- Share a JIRA ticket you'd like to work on, OR
- Ask about a specific capability you'd like to explore, OR
- Request "Show me a demo" for a sample workflow

**Questions?** Feel free to ask about any aspect. The goal is to understand the available capabilities and know that guidance is available when you need it.

---

*This onboarding typically takes 5-10 minutes, but we can go as deep as you want on any topic. The learning curve is gentle because you don't need to master everything at once - just understand the possibilities and know that guidance is always available.*
