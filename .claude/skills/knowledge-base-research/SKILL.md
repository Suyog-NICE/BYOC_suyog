---
name: "Knowledge Base Research"
description: "Research institutional knowledge using ChromaDB, Confluence, and git history to answer documentation, architecture, and expert identification questions"
when_to_use: "When user asks knowledge base questions like 'How does X work?', 'What is the architecture of Y?', 'Where can I find documentation about Z?', or 'Who is the expert in this area?'"
allowed-tools: "Skill(memory-long-term-management), mcp__atlassian__confluence_search, mcp__atlassian__confluence_get_page, mcp__chroma__chroma_query_documents, Bash(git log:*), Bash(git:*), Bash(cxone-kb:*)"
---

# Knowledge Base Research Skill

## Purpose

This skill guides you on how to research and answer knowledge base questions by leveraging institutional knowledge stored in ChromaDB, official documentation in Confluence, and git history for expert identification.

## When to Use This Skill

Use this skill when users ask:
- **Architecture questions**: "How does X work?", "What is the architecture of Y?"
- **Documentation questions**: "Where can I find documentation about Z?"
- **Process questions**: "What's the process for deploying to production?"
- **Pattern questions**: "What are the best practices for feature toggles?"
- **Expert identification**: "Who is the expert in authentication?", "Who should I ask about OAuth?"

## Handling Unknown Acronyms

**IMPORTANT**: If the user's question contains unknown acronyms that you need to understand before researching:

1. **First**: Read the DX Dictionary on Confluence: https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635726898/DX+Dictionary
   - Use Atlassian MCP `confluence_get_page` with `page_id: "2635726898"`
   - This is the canonical source for DX-specific acronyms and terminology

2. **If not found**: Do ONE additional Confluence search for the acronym
   - Use `confluence_search` with the acronym as query
   - Check if other documentation defines it

3. **Maximum 2 attempts total** - Don't spend excessive time on acronym lookup
   - If still unclear after 2 attempts, **explicitly admit** you couldn't resolve the acronym
   - Don't guess or make assumptions about undefined acronyms
   - Suggest to the user that if the acronym is relevant, it should be added to the DX Dictionary: https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635726898/DX+Dictionary

**Example workflow (acronym found):**
```
User asks: "How does the DFO integrate with ACD?"

1. Check DX Dictionary for "DFO" and "ACD"
2. Found: DFO = Digital First Omnichannel, ACD = Automatic Call Distribution
3. Now proceed with main research using correct terminology
```

**Example workflow (acronym not found):**
```
User asks: "How does the XYZ module work with authentication?"

1. Check DX Dictionary for "XYZ" - not found
2. Confluence search for "XYZ" - no relevant results
3. Response: "I couldn't find a definition for 'XYZ' in the DX Dictionary or Confluence.
   Could you clarify what XYZ refers to? If this is a relevant acronym used in your team,
   consider adding it to the DX Dictionary: https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635726898/DX+Dictionary"
```

**Note**: This only applies if Atlassian MCP is available. If not, skip acronym lookup and proceed with research or ask user for clarification.

## Tool Setup

**IMPORTANT**: Before using any Bash commands (e.g. `cxone-kb`, `git log`), you MUST first load the Bash tool schema by calling `ToolSearch` with query `"select:Bash"`. This avoids parameter validation errors from using the tool before its schema is loaded.

## Available Research Tools

### 1. ChromaDB Search (Always Available)

Search ChromaDB's `learnings` collection for institutional knowledge using the `memory-long-term-management` skill:

**What to search for:**
- Architecture overviews and system designs
- Technical patterns and best practices
- Historical decisions and their reasoning
- Component relationships and dependencies
- Expert knowledge (explicit statements like "Person X is expert in Y, Z")
- Expert attribution from code review learnings (who provided the insight)

**When to use:**
- Questions about "how things work" internally
- Architecture and design questions
- Best practices and patterns
- Technical decisions and trade-offs
- Finding who is expert in specific areas
- Finding who provided specific architectural insights or patterns

**Example searches:**
- "platform-backend architecture"
- "feature toggle removal process"
- "elasticsearch query patterns"
- "oauth authentication flow"
- "expert authentication" or "expert oauth" (to find stored expertise)
- Search for specific area/pattern to see which reviewers provided insights

### 2. Confluence Search (If Available)

If Atlassian MCP is configured, search Confluence for official documentation:

**What to search for:**
- Official documentation pages
- Architecture diagrams and specs
- Team processes and workflows
- Product feature documentation
- Team ownership and responsibility pages

**When to use:**
- Questions about official processes
- Product features and capabilities
- Team workflows and standards
- Published architecture documentation
- Team structure and area ownership (search for "team", "ownership", "responsible")

**Note**: Confluence access requires your GitHub username to be configured in `DX_CLAUDE_ATLASSIAN_USER_TOKENS`. If not available, focus on ChromaDB search and git history.

### 3. Git History (For Expert Identification)

Use git commands to identify experts and frequent contributors to specific areas:

```bash
# Find top contributors to a specific file/directory
git log --format='%an' -- path/to/file | sort | uniq -c | sort -rn | head -5

# Find who last modified specific files
git log -n 10 --format='%an - %s' -- path/to/directory/

# Find experts in specific code patterns (e.g., who works on auth)
git log --all --format='%an' --grep='auth' | sort | uniq -c | sort -rn | head -5
```

**When to use:**
- Questions like "Who is the expert in X?"
- "Who should I ask about Y?"
- "Who maintains Z component?"
- Finding active contributors to specific areas

**What to look for:**
- Frequent committers to specific files/directories
- Authors of recent significant changes
- People who work on related features/patterns
- Combination with ChromaDB learnings (who gave the feedback)

## Research Workflows

### For General Knowledge Questions

Follow this 5-step workflow:

1. **ChromaDB First**: Search learnings collection for relevant institutional knowledge
2. **Confluence Second**: If Atlassian MCP available and ChromaDB search insufficient
3. **Code Search**: If still needed, search repository code/docs directly
4. **Synthesize**: Combine findings from multiple sources
5. **Cite Sources**: Always reference where information came from (ChromaDB, Confluence URL, file:line)

**Example Response:**
```markdown
@username Based on institutional knowledge and documentation:

**From ChromaDB learnings** (`platform-backend/architecture/system-overview`):
- Platform Backend is a monolithic PHP application with 1.1M+ lines
- Uses mix of Slim, Symfony, and Nette components
- [detailed architecture points...]

**From Confluence** (https://confluence.example.com/...):
- [official documentation points...]

**From codebase** (`src/README.md:15-30`):
- [code-level details...]
```

### For Expert Identification Questions ("Who is the expert in X?")

Follow this 5-step workflow:

1. **ChromaDB First**: Search for:
   - Explicit expertise statements (e.g., "Person X is expert in authentication")
   - Learnings in that area to see who provided insights
   - Area-specific knowledge with author attribution
2. **Git History**: Analyze commit history for frequent contributors
3. **Confluence**: Search for team ownership pages (if available)
4. **Synthesize**: Combine explicit expertise, git stats, and learning attribution
5. **Provide Context**: Include both stated expertise and activity evidence

**Example Response:**
```markdown
@username Based on institutional knowledge and git history:

**From ChromaDB learnings** (explicit expertise):
- Found learning stating: "@developer2 is expert in authentication flows, OAuth, and JWT implementation"
- @developer1 provided insights on "Constructor Visibility and Inheritance Patterns"
- @developer2 also authored "Functional Programming Patterns" and "Performance Optimization" learnings

**Top contributors to authentication module** (git log analysis):
1. @developer1 - 67 commits, most recent work on OAuth flows
2. @developer2 - 43 commits, JWT implementation and token validation
3. @developer3 - 38 commits, authentication middleware refactoring

**Recommendation**: @developer2 is the documented expert in authentication (per stored knowledge). For recent implementation details, @developer1 has been most active. Both would be excellent resources depending on whether you need architectural guidance (developer2) or current implementation details (developer1).
```

## When No Knowledge Found

If searches return no results:

1. **Acknowledge the gap**: "I couldn't find existing documentation about X"
2. **Offer alternatives**: "I can search the codebase directly or help create documentation"
3. **Suggest next steps**: "Would you like me to analyze the code and document what I find?"

## Important Guidelines

### Always Cite Sources

Every piece of information should be clearly attributed:
- ChromaDB: Reference the learning document ID or title
- Confluence: Include the full URL
- Codebase: Include `filename:line` references
- Git history: Include commit counts and recent activity descriptions

### Prioritize Speed

- Start with ChromaDB (fastest, most relevant)
- Only search Confluence if ChromaDB insufficient
- Only dive into code if neither has answers
- Don't spend multiple turns re-analyzing what's already documented

### Combine Multiple Sources

The best answers synthesize information from:
- Institutional knowledge (ChromaDB)
- Official documentation (Confluence)
- Current code state (codebase)
- Activity patterns (git history)

### Be Transparent

If you:
- Can't access certain tools (e.g., Confluence not configured)
- Find conflicting information
- Need more specificity from user

Tell them clearly and suggest alternatives.

## Examples

### Example 1: Architecture Question

**User**: "How does platform-backend handle authentication?"

**Your Response:**
1. Search ChromaDB for "platform-backend authentication"
2. Find stored learning with architecture overview
3. Cite the learning and provide summary
4. Offer to search for specific implementation details if needed

### Example 2: Expert Identification

**User**: "Who is the expert in OAuth implementation?"

**Your Response:**
1. Search ChromaDB for "expert oauth" or "oauth"
2. Check git history: `git log --all --format='%an' --grep='oauth' | sort | uniq -c | sort -rn`
3. Search Confluence for team ownership (if available)
4. Synthesize findings and provide recommendations with context

### Example 3: Process Question

**User**: "What's the process for removing a feature toggle?"

**Your Response:**
1. Search ChromaDB for "feature toggle removal process"
2. Check if repository has specific skills (likely does for platform-backend)
3. Reference the skill and any stored learnings
4. Provide step-by-step guidance from combined sources

## Integration with Other Tools

This skill works alongside:
- **memory-long-term-management skill**: For ChromaDB operations
- **Atlassian MCP**: For Confluence searches
- **GitHub MCP**: For code searches and references
- Standard git commands for history analysis
