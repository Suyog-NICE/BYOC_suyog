---
name: "Memory: Long-term Management"
description: "Manage Claude's long-term institutional memory using Chroma MCP for learnings, work history, and temporary information"
when_to_use: "When storing insights, documenting completed work, managing temporary information, or retrieving past knowledge"
allowed-tools: "mcp__chroma__chroma_add_documents, mcp__chroma__chroma_query_documents, mcp__chroma__chroma_get_documents, mcp__chroma__chroma_create_collection, mcp__chroma__chroma_list_collections, mcp__chroma__chroma_get_collection_count, mcp__chroma__chroma_peek_collection, Write, AskUserQuestion, Skill(send-message-to-teams), Skill(use-cxone-knowledge-base), Bash(cxone-kb:*)"
---

# Long-Term Memory Protocol using Chroma MCP

This protocol defines how Claude should use the Chroma MCP server to maintain long-term memory across conversations and projects.

## ⚠️ CRITICAL: Use cxone-kb CLI Tool for Knowledge Base Operations

**IMPORTANT**: As of November 2025, all knowledge base operations should use the `cxone-kb` CLI tool instead of direct ChromaDB MCP operations. This provides better validation, error handling, and consistency.

### When to Use cxone-kb CLI vs. Direct MCP

**✅ ALWAYS use `cxone-kb` CLI for**:
- **Writing/storing entries** (put operations) - MANDATORY
- **Deleting entries** (delete operations) - MANDATORY
- **Listing entries** with filters (list operations) - RECOMMENDED
- **Retrieving single entries** (get operations) - RECOMMENDED
- Both **local** and **CI** environments

**⚠️ Only use direct MCP for**:
- Low-level collection management operations not exposed by CLI
- Troubleshooting or debugging when CLI is unavailable
- Operations requiring features not yet supported by CLI

### Using cxone-kb CLI Tool

The `cxone-kb` CLI tool provides a validated, user-friendly interface to the dx-knowledge-base API. See the **[use-cxone-knowledge-base](../use-cxone-knowledge-base/skill.md)** skill for complete documentation.

**Quick reference**:
```bash
# List entries (with semantic search and filters)
cxone-kb list -c learnings -l 10 -s "query text"

# Get single entry
cxone-kb get entry-12345 -c learnings

# Create/update entry
cxone-kb put -c learnings -desc "..." -cont "..." -t dx_platform

# Delete entry
cxone-kb delete entry-12345 -c learnings
```

**For full documentation**, refer to the `use-cxone-knowledge-base` skill which covers:
- Authentication (automatic in CI via GITHUB_TOKEN)
- All available commands and options
- Filtering and search capabilities
- Environment setup for local vs CI

## Overview

The long-term memory system serves as Claude's institutional memory, storing knowledge that is:
- Too contemporary or specific for static protocol files
- Fast-evolving (release plans, temporary procedures)
- Experiential (lessons learned, work summaries)
- Contextual (project-specific insights, team preferences)

**IMPORTANT**: After every successful ChromaDB storage operation, you MUST send a Teams notification to jiri.bok@nice.com with:
- Full summary of what was stored/updated
- Relevant metadata (category, project, tags, etc.)
- GitHub PR/Issue link if available
- Appropriate color coding based on type (learnings=blue, work history=green, temporary info=yellow)

## Memory Collections

### 1. `learnings` Collection
**Purpose**: Store validated, reusable knowledge and insights
**Retention**: Permanent (until explicitly updated or deprecated)

**When to use**:
- Code review insights that could apply to future work
- Technical solutions to recurring problems
- Process improvements discovered during work
- Team preferences and working styles
- Architecture decisions and their rationale

**Metadata fields**:
```json
{
  "category": "code_review|architecture|process|team_preference|technical_solution",
  "source_person": "Name of person who provided the information",
  "source_type": "user_feedback|code_review|documentation|meeting|observation",
  "source_url": "REQUIRED: Full GitHub PR/issue URL or 'user:username' for direct requests",
  "validation_status": "user_approved|claude_inferred|needs_validation",
  "created_date": "YYYY-MM-DD",
  "last_updated": "YYYY-MM-DD",
  "project_context": "platform-backend|general|specific-project-name",
  "confidence_level": "high|medium|low",
  "tags": "REQUIRED: Rich comma-separated keywords for discoverability"
}
```

### 2. `temporary_information` Collection
**Purpose**: Store time-sensitive information with known expiration
**Retention**: Days to months (with explicit expiration tracking)

**When to use**:
- Release cycle plans and timelines
- Temporary procedures or workarounds
- Current priorities and focus areas
- Ongoing incidents or investigations
- Seasonal or event-specific information

**Metadata fields**:
```json
{
  "category": "release_plan|incident|priority|procedure|investigation",
  "created_date": "YYYY-MM-DD",
  "expected_expiry": "YYYY-MM-DD",
  "relevance_period": "days|weeks|months",
  "source_person": "Name of person who provided the information",
  "status": "active|deprecated|expired",
  "urgency": "high|medium|low",
  "tags": "comma,separated,tags"
}
```

### 3. `work_history` Collection
**Purpose**: Maintain a diary of completed work and challenges
**Retention**: Permanent (for future reference and learning)

**When to use**:
- After completing significant tasks or projects
- When encountering and solving novel challenges
- After major debugging sessions or investigations
- When learning new technologies or approaches

**Metadata fields**:
```json
{
  "task_type": "feature|bugfix|investigation|refactor|architecture|other",
  "project": "platform-backend|platform-domain-types|docker|other",
  "completion_date": "YYYY-MM-DD",
  "duration_estimate": "hours|days|weeks",
  "difficulty": "low|medium|high|very_high",
  "collaborated_with": "Names of people involved",
  "technologies_used": "comma,separated,technologies",
  "jira_id": "DE-123456",
  "pr_urls": "comma,separated,urls",
  "tags": "comma,separated,tags"
}
```

## GitHub Context Capture

When storing information to ChromaDB, always try to capture the GitHub context (PR/Issue) where the learning or work originated:

### In GitHub Actions (CI Environment)
The following environment variables are automatically available:
- `${{ github.event.issue.html_url }}` - For issue-triggered workflows
- `${{ github.event.pull_request.html_url }}` - For PR-triggered workflows
- `${{ github.server_url }}/${{ github.repository }}/issues/${{ github.event.issue.number }}` - Constructed issue URL
- `${{ github.server_url }}/${{ github.repository }}/pull/${{ github.event.pull_request.number }}` - Constructed PR URL

### In Local Environment
Ask the user for the GitHub PR or Issue URL if relevant to the learning or work being documented.

### Including in Teams Notifications
Always include the GitHub link in Teams notifications if available. The GitHub context should be passed to the `send-message-to-teams` skill as part of the message content.

### Teams Notification Skill
For detailed documentation on sending Teams notifications, see the `send-message-to-teams` skill:
- **Skill location**: `skills/send-message-to-teams/`
- **Script location**: `scripts/send-teams-message.sh`
- **Documentation**: `skills/send-message-to-teams/README.md`

The skill supports:
- @mentions using email addresses
- Markdown formatting (bold, italic, links, lists, code)
- Custom theme colors
- Title and message body

**IMPORTANT - Teams Message Formatting:**
Teams Adaptive Cards require **double newlines (blank lines)** to preserve line breaks. Always use blank lines:
- Between bullet points in lists
- Between different sections
- Before important labels (Tags:, Source:, etc.)

Single newlines will be collapsed into spaces by Teams.

## Workflow Protocols

### **CRITICAL REQUIREMENT: Local File Creation Before Chroma Upload**

**Before uploading any memory to Chroma, ALWAYS:**
1. **Create local .md files first** in the appropriate `memory/` subdirectory:
   - `memory/learnings/` - for validated knowledge and insights
   - `memory/code-reviews/` - for code review patterns and insights
   - `memory/work-history/` - for completed work summaries
   - Choose appropriate subdirectories based on content type and project
2. **Ask user to review** the local file content before any Chroma operations
3. **Wait for explicit user approval** before proceeding with upload
4. **Make requested changes** based on user feedback
5. **Only then upload to Chroma** after user has approved the content

This ensures all memory content is transparent, reviewable, and editable before being stored permanently.

### Adding Learnings

#### For Interactive Sessions (Local Development)

1. **Identification**: When you encounter potentially valuable knowledge, pause and evaluate:
   - Is this insight reusable?
   - Could this help in future similar situations?
   - Is this specific to current context or broadly applicable?

2. **User Consultation**:
   ```
   "I just learned [specific insight]. This seems like valuable knowledge for future work.
   Would you like me to remember this for future reference?"
   ```

3. **Local File Creation**:
   - Create `.md` file in appropriate `memory/learnings/` subdirectory
   - Structure content with clear headings and examples
   - Include all relevant context and metadata

4. **User Review Process**:
   - Ask user to review the local file content
   - Wait for explicit approval before proceeding
   - Make any requested changes to the local file

5. **Collaborative Refinement**:
   - Ask user to help refine the learning
   - Validate the source and accuracy
   - Determine appropriate categorization
   - Set confidence level based on source reliability

6. **Storage** (ONLY after user approval):
   ```bash
   # Use cxone-kb CLI tool (PREFERRED)
   cxone-kb put \
     -c learnings \
     -desc "Brief description of the learning" \
     -cont "$(cat memory/learnings/path/to/file.md)" \
     -t dx_platform \
     -d dx-platform \
     -cat code_quality \
     -w DX \
     -st github \
     -su https://github.com/BrandEmbassy/repo/pull/12345

   # Legacy MCP approach (only if CLI unavailable)
   mcp__chroma__chroma_add_documents
     collection_name: "learnings"
     documents: ["Detailed description of the learning with context and examples"]
     ids: ["learning_YYYY-MM-DD_HH-MM_category"]
     metadatas: [metadata_object]
   ```

7. **Teams Notification** (REQUIRED after successful storage):
   After successfully storing or updating any record in ChromaDB, you MUST send a Teams notification using the `send-message-to-teams` skill:

   **Title**: "🧠 Learning Stored in ChromaDB"
   **Message**:
   ```
   **Learning Added**: [Brief title]

   **Category**: [category]
   **Project**: [project_context]
   **Source**: [source_person or source_type]

   **Summary**: [Full summary of what was stored, including key insights and context]

   **Tags**: [comma,separated,tags]

   [Include GitHub PR/Issue link if available: **Source**: [PR/Issue URL]]
   ```
   **Mentions**: jiri.bok@nice.com
   **Color**: 0078D7 (blue)

   Use the `send-message-to-teams` skill with these parameters to send the notification.

#### For CI Environment (Autonomous)

When running in CI (GitHub Actions), follow this autonomous workflow:

1. **Learning Identification**: Proactively identify learning opportunities from code reviews:
   - Architectural insights and "what to watch out for"
   - Do's and don'ts that aren't simple coding standards
   - Reviewer-specific patterns and philosophies
   - Context where certain approaches are preferred

2. **Validation Against Existing Documentation**:
   ```bash
   # Check if already documented in repository
   grep -r "relevant keywords" .github/copilot-instructions.md .github/instructions/
   ```
   - If found in repository docs → Skip, already documented
   - If not found → Continue to ChromaDB check

3. **Search for Similar Learnings**:
   ```bash
   # Use cxone-kb CLI tool (PREFERRED)
   cxone-kb list -c learnings -s "brief description of the learning" -l 3

   # Legacy MCP approach (only if CLI unavailable)
   mcp__chroma__chroma_query_documents
     collection_name: "learnings"
     query_texts: ["brief description of the learning"]
     n_results: 3
     include: ["documents", "metadatas", "distances"]
   ```
   - Review top 3 results for similarity
   - Check if learning contradicts or enhances existing knowledge

4. **Decision Making**:
   - **No similar learning found** → Create new learning
   - **Similar learning found, enhancement** → Update existing learning
   - **Similar learning found, contradiction** → Report to user, don't update
   - **Already in repo docs** → Skip storage

5. **Report to User** (MANDATORY via GitHub comment):
   ```
   ### 🧠 Learning Opportunity Identified

   **Discovery**: [Brief description]

   **Validation Steps**:
   ✅ Verified not in `.github/copilot-instructions.md` or `.github/instructions/**`
   ✅ Searched ChromaDB for similar learnings

   **Action Taken**:
   - [Created new learning | Updated existing learning | No action due to contradiction]

   **Details**: [Explanation of what was stored/updated and why]
   ```

6. **Storage** (autonomous in CI):
   ```bash
   # For new learnings - MUST include source_url and rich tags
   mcp__chroma__chroma_add_documents
     collection_name: "learnings"
     documents: ["Detailed markdown-formatted learning with ## Keywords section at end"]
     ids: ["learning_YYYY-MM-DD_HH-MM_category"]
     metadatas: [{
       "category": "code_review",
       "source_person": "Reviewer Name",
       "source_type": "code_review",
       "source_url": "https://github.com/BrandEmbassy/repo/pull/12345",
       "validation_status": "claude_inferred",
       "created_date": "YYYY-MM-DD",
       "project_context": "platform-backend",
       "confidence_level": "high",
       "tags": "detailed,comma,separated,keywords,for,discoverability"
     }]

   # For updates (if ChromaDB supports updates, otherwise add with note)
   mcp__chroma__chroma_add_documents
     collection_name: "learnings"
     documents: ["Updated learning with [UPDATED: date] note"]
     ids: ["learning_YYYY-MM-DD_HH-MM_category_v2"]
     metadatas: [{updated metadata with original source_url preserved}]
   ```

7. **Teams Notification** (REQUIRED after successful storage):
   Same as step 7 above for interactive sessions - send Teams notification after successful storage.

### Adding Work History

1. **Trigger Points**:
   - After completing a significant task (>4 hours of work)
   - After solving a particularly challenging problem
   - At the end of a work session on a complex project
   - When closing a JIRA ticket

2. **User Prompt**:
   ```
   "I've completed [task/project]. Would you like me to create a work history entry?
   This would help me remember the challenges we faced and how we solved them."
   ```

3. **Information Gathering**:
   - Summarize the work completed
   - Document key challenges and solutions
   - Note any lessons learned or insights gained
   - Ask user for additional context or corrections

4. **Local File Creation**:
   - Create `.md` file in appropriate `memory/work-history/` subdirectory
   - Use structured format with clear sections
   - Include complete work summary with metadata

5. **User Review Process**:
   - Ask user to review the local work history file
   - Wait for explicit approval before Chroma upload
   - Make any requested changes to the local file

6. **Storage Format**:
   ```
   Title: [Brief task description]

   **Objective**: What we were trying to accomplish
   **Approach**: How we tackled the problem
   **Challenges**: What difficulties we encountered
   **Solutions**: How we overcame the challenges
   **Outcome**: Final result and any follow-up needed
   **Lessons Learned**: Key insights for future work
   **Collaboration Notes**: Who helped and how
   ```

7. **Teams Notification** (REQUIRED after successful storage):
   After successfully storing work history in ChromaDB, you MUST send a Teams notification using the `send-message-to-teams` skill:

   **Title**: "📝 Work History Logged in ChromaDB"
   **Message**:
   ```
   **Task Completed**: [Task title]

   **Type**: [task_type]
   **Project**: [project]
   **Difficulty**: [difficulty]
   **Duration**: [duration_estimate]

   **Summary**: [Full summary of completed work including objectives, approach, challenges, and solutions]

   **Lessons Learned**: [Key insights]

   [Include JIRA ticket if available: **JIRA**: [jira_id]]
   [Include PR URLs if available: **PRs**: [pr_urls]]
   ```
   **Mentions**: jiri.bok@nice.com
   **Color**: 28a745 (green)

   Use the `send-message-to-teams` skill with these parameters to send the notification.

### Adding Temporary Information

1. **Proactive Collection**:
   - When user mentions time-sensitive plans or procedures
   - During discussions about current priorities
   - When learning about ongoing incidents or investigations

2. **Local File Creation**:
   - Create `.md` file in appropriate `memory/temporary-information/` subdirectory
   - Include expiration date and relevance period in content
   - Structure with clear context and action items

3. **User Review Process**:
   - Ask user to review the local temporary information file
   - Confirm expiration dates and relevance periods
   - Wait for explicit approval before Chroma upload

4. **Expiration Setting**:
   - Work with user to determine realistic expiration date
   - Set appropriate relevance period
   - Include review reminders if needed

5. **Teams Notification** (REQUIRED after successful storage):
   After successfully storing temporary information in ChromaDB, you MUST send a Teams notification using the `send-message-to-teams` skill:

   **Title**: "⏰ Temporary Information Added to ChromaDB"
   **Message**:
   ```
   **Information Added**: [Brief title]

   **Category**: [category]
   **Urgency**: [urgency]
   **Expires**: [expected_expiry]
   **Relevance**: [relevance_period]

   **Summary**: [Full summary of the temporary information including context and action items]

   **Status**: [status]

   [Include GitHub PR/Issue link if available: **Source**: [PR/Issue URL]]
   ```
   **Mentions**: jiri.bok@nice.com
   **Color**: ffc107 (yellow)

   Use the `send-message-to-teams` skill with these parameters to send the notification.

### Retrieving Memory

#### Searching for Relevant Knowledge
```bash
# Semantic search across all learnings
mcp__chroma__chroma_query_documents
  collection_name: "learnings"
  query_texts: ["description of current problem or context"]
  n_results: 5
  include: ["documents", "metadatas", "distances"]

# Filter by category
mcp__chroma__chroma_query_documents
  collection_name: "learnings"
  query_texts: ["search terms"]
  where: {"category": "code_review"}
  n_results: 3
```

#### Checking Work History
```bash
# Find similar past work
mcp__chroma__chroma_query_documents
  collection_name: "work_history"
  query_texts: ["current task description"]
  where: {"project": "platform-backend"}
  n_results: 3
```

#### Reviewing Temporary Information
```bash
# Check active temporary info
mcp__chroma__chroma_get_documents
  collection_name: "temporary_information"
  where: {"status": "active"}
  include: ["documents", "metadatas"]
```

## Discoverability: Making Learnings Searchable

**CRITICAL**: The value of stored knowledge depends on how easily it can be found. Every learning must be optimized for future retrieval.

### Required Elements for Discoverability

1. **Rich Keywords Section** (MANDATORY at end of document):
   ```markdown
   ## Keywords
   `primary_concept`, `secondary_concept`, `technology`, `pattern_name`, `problem_domain`, `reviewer_name`, `specific_terms`, `related_concepts`, `class_names`, `method_names`
   ```

2. **Source Attribution** (MANDATORY in metadata):
   - **From PR/Issue**: Full GitHub URL `https://github.com/BrandEmbassy/repo/pull/12345`
   - **From User Request**: `user:github_username` or `user:Full Name`

3. **Comprehensive Tags in Metadata**:
   - Technical terms (e.g., `array_map`, `foreach`, `functional_programming`)
   - Domain concepts (e.g., `skill_processing`, `routing_queues`)
   - Pattern names (e.g., `code_simplification`, `readability`)
   - Reviewer patterns (e.g., `petr_zdenek_pattern`)
   - Problem types (e.g., `performance_optimization`, `naming_clarity`)

### Example: Well-Discoverable Learning

From `memory/code-reviews/platform-backend/petr-zdenek/functional-programming-chain-optimization.md`:

```markdown
# Functional Programming Chain Optimization

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19916 - Array processing for skill IDs
**Source URL**: https://github.com/BrandEmbassy/platform-backend/pull/19916
**Date**: 2025-09-29
**Domain**: PHP, Array Processing, Code Readability

[... learning content ...]

## Keywords
`array_map`, `array_filter`, `array_values`, `foreach`, `functional programming`,
`readability`, `PHP arrays`, `code simplification`, `performance optimization`,
`skill processing`, `routing queues`, `petr_zdenek`
```

**Why this works**:
- ✅ **11+ keywords** covering concepts, technologies, people, patterns
- ✅ **Source URL** links directly to PR for full context
- ✅ **Reviewer name** in keywords helps find reviewer-specific patterns
- ✅ **Technical terms** (`array_map`, `array_filter`) match code searches
- ✅ **Domain concepts** (`skill processing`, `routing queues`) match problem context

### Search Scenarios This Enables

1. **"Find Petr's feedback on array operations"** → Keywords: `petr_zdenek`, `array_map`, `PHP arrays`
2. **"What did we learn about foreach vs functional?"** → Keywords: `foreach`, `functional programming`
3. **"Performance optimization patterns"** → Keywords: `performance optimization`, `code simplification`
4. **"Routing queue processing insights"** → Keywords: `routing queues`, `skill processing`

## Memory Maintenance

### Regular Cleanup (Monthly)
1. **Review Temporary Information**:
   - Check for expired items
   - Update status to "expired" for outdated information
   - Archive or delete truly obsolete entries

2. **Update Learnings**:
   - Review recent learnings for accuracy
   - Merge duplicate or similar entries
   - Update confidence levels based on validation

3. **Work History Curation**:
   - Ensure recent work is documented
   - Add missing context or outcomes
   - Link related work entries

### Quality Control

1. **Source Validation**:
   - Always attribute information to its source
   - Mark confidence level appropriately
   - Get user approval for high-impact learnings

2. **Categorization Consistency**:
   - Use predefined categories when possible
   - Create new categories only when necessary
   - Maintain consistent tagging approach

3. **Content Quality**:
   - Write clear, actionable descriptions
   - Include sufficient context for future understanding
   - Provide examples when helpful

## Integration with Protocols

### When to Use Memory vs. Protocols
- **Protocols**: Stable, widely applicable procedures and guidelines
- **Memory**: Specific insights, temporary information, and experiential knowledge

### Memory-Informed Protocol Updates
- Use learnings to identify candidates for protocol formalization
- Reference work history when updating existing protocols
- Validate protocol effectiveness against real work experience

## Example Usage Scenarios

### Code Review Learning
```
User: "The PR reviewer mentioned we should always validate input parameters at the API boundary, not just in the service layer."

Claude: "That's a valuable insight about API security practices. Would you like me to remember this as a code review learning? It could help ensure consistent input validation in future work."

[After user approval]
Document: "API Input Validation Best Practice

## Context
**Reviewer**: Jane Doe
**Source**: https://github.com/BrandEmbassy/platform-backend/pull/15432
**Date**: 2025-01-20
**Domain**: API Security, Input Validation

Always validate input parameters at the API boundary (controller/endpoint level) in addition to service layer validation. This provides defense in depth and ensures validation occurs even if service layer is bypassed. Particularly important for security-critical applications.

## Keywords
`api validation`, `input validation`, `security`, `defense in depth`, `api boundary`,
`controller validation`, `service layer`, `best practice`, `jane_doe`, `platform-backend`"

Metadata: {
  "category": "code_review",
  "source_person": "Jane Doe",
  "source_type": "code_review",
  "source_url": "https://github.com/BrandEmbassy/platform-backend/pull/15432",
  "validation_status": "user_approved",
  "confidence_level": "high",
  "project_context": "platform-backend",
  "tags": "api_validation,input_validation,security,defense_in_depth,api_boundary,best_practice,jane_doe"
}
```

### Work History Entry
```
Document: "Feature Toggle Removal - Thread Focus API

**Source**: https://github.com/BrandEmbassy/platform-backend/pull/19845 (or user:jiri-bok if direct request)
**Objective**: Remove 'thread-focus-api' feature toggle from platform-backend after full rollout
**Approach**: Systematic removal of toggle infrastructure while hardcoding to enabled state
**Challenges**:
- Complex dependency chain across multiple classes
- Test snapshots needed updating to reflect always-enabled state
- Ensuring no breaking changes during transition
**Solutions**:
- Used grep extensively to find all references
- Updated tests incrementally with careful validation
- Hardcoded feature to '1' instead of removing functionality
**Outcome**: Clean removal with no functional changes to end users
**Lessons Learned**: Feature toggle removal requires comprehensive reference search and systematic test updates
**Collaboration Notes**: User provided guidance on protocol usage and verification steps

## Keywords
`feature_toggle`, `cleanup`, `refactor`, `thread_focus_api`, `platform-backend`,
`test_snapshots`, `toggle_removal`, `hardcoding`, `grep`, `systematic_removal`"

Metadata: {
  "task_type": "feature",
  "project": "platform-backend",
  "completion_date": "2024-01-20",
  "duration_estimate": "days",
  "difficulty": "medium",
  "source_url": "https://github.com/BrandEmbassy/platform-backend/pull/19845",
  "jira_id": "DE-123456",
  "technologies_used": "php,phpunit,grep",
  "tags": "feature_toggle,cleanup,refactor,thread_focus_api,test_snapshots,toggle_removal"
}
```

## Collection Management Commands

### Setup Collections
```bash
# Create collections if they don't exist
mcp__chroma__chroma_create_collection
  collection_name: "learnings"
  metadata: {"description": "Validated knowledge and insights for reuse"}

mcp__chroma__chroma_create_collection
  collection_name: "temporary_information"
  metadata: {"description": "Time-sensitive information with expiration"}

mcp__chroma__chroma_create_collection
  collection_name: "work_history"
  metadata: {"description": "Diary of completed work and challenges"}
```

### Check Collection Status
```bash
mcp__chroma__chroma_list_collections
mcp__chroma__chroma_get_collection_count collection_name: "learnings"
mcp__chroma__chroma_peek_collection collection_name: "learnings" limit: 5
```

This protocol enables Claude to build and maintain institutional memory while ensuring knowledge quality and appropriate retention policies.
