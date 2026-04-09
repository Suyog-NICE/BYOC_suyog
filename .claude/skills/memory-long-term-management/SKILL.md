---
name: "Memory: Long-term Management"
description: "Manage Claude's long-term institutional memory using cxone-kb CLI tool for learnings, work history, and temporary information"
when_to_use: "When storing insights, documenting completed work, managing temporary information, or retrieving past knowledge"
allowed-tools: "Skill(use-cxone-knowledge-base), Bash(cxone-kb:*), Write, AskUserQuestion, Skill(send-message-to-teams)"
---

# Long-Term Memory Protocol using cxone-kb CLI

This protocol defines how Claude should use the `cxone-kb` CLI tool to maintain long-term memory across conversations and projects through the dx-knowledge-base backend service.

## Using cxone-kb CLI Tool

The `cxone-kb` CLI tool provides a validated, user-friendly interface to the dx-knowledge-base API. See the **[use-cxone-knowledge-base](../use-cxone-knowledge-base/skill.md)** skill for complete documentation.

**Quick reference**:
```bash
# List entries (with semantic search and filters)
cxone-kb list -c learnings -s "query text" -l 10

# Get single entry
cxone-kb get entry-12345

# Create/update entry
cxone-kb put -c learnings -desc "..." -cont "..." -t dx_platform -d dx-platform -cat code_quality -w DX

# Delete entry
cxone-kb delete entry-12345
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

**IMPORTANT**: After every successful knowledge base storage operation (using cxone-kb CLI), you MUST send a Teams notification to jiri.bok@nice.com with full summary, metadata, and GitHub PR/Issue link if available.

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

### 2. `temporary_information` Collection
**Purpose**: Store time-sensitive information with known expiration
**Retention**: Days to months (with explicit expiration tracking)

**When to use**:
- Release cycle plans and timelines
- Temporary procedures or workarounds
- Current priorities and focus areas
- Ongoing incidents or investigations
- Seasonal or event-specific information

**Special parameter**: `-e, --expires-at`: Expiration date in YYYY-MM-DD format

### 3. `work_history` Collection
**Purpose**: Maintain a diary of completed work and challenges
**Retention**: Permanent (for future reference and learning)

**When to use**:
- After completing significant tasks or projects
- When encountering and solving novel challenges
- After major debugging sessions or investigations
- When learning new technologies or approaches

### Common CLI Parameters (for all collections)

All collections support these parameters via `cxone-kb put`:
- `-t, --team`: Team name (dx_devops, dx_platform, dx_chat, dx_channels, dx_mobile_sdk)
- `-d, --domain`: Domain (dx-platform, dx-routing-integration, dx-entity-management-integration, dx-chat, dx-email, VC, IFM, CMA)
- `-cat, --category`: Category (architecture, code_quality, infrastructure, release_planning)
- `-w, --workstream`: Workstream (AOR, ESC, DX)
- `-st, --source-type`: Source type (github, confluence, teams, local_chat, jenkins_dashboard)
- `-su, --source-url`: Full GitHub PR/issue URL or 'user:username' for direct requests
- `-r, --repository`: Repository name (e.g., BrandEmbassy/platform-backend)

## GitHub Context Capture

When storing information to the knowledge base, always try to capture the GitHub context (PR/Issue) where the learning or work originated:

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

### **CRITICAL REQUIREMENT: Local File Creation Before Knowledge Base Upload**

**Before uploading any memory to the knowledge base (via cxone-kb CLI), ALWAYS:**
1. **Create local .md files first** in the appropriate `memory/` subdirectory:
   - `memory/learnings/` - for validated knowledge and insights
   - `memory/code-reviews/` - for code review patterns and insights
   - `memory/work-history/` - for completed work summaries
   - Choose appropriate subdirectories based on content type and project
2. **Ask user to review** the local file content before any knowledge base operations
3. **Wait for explicit user approval** before proceeding with upload
4. **Make requested changes** based on user feedback
5. **Only then upload using cxone-kb CLI** after user has approved the content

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
   # Use cxone-kb CLI tool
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
   ```

7. **Teams Notification** (REQUIRED after successful storage)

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
   - If not found → Continue to knowledge base check

3. **Search for Similar Learnings**:
   ```bash
   # Use cxone-kb CLI tool
   cxone-kb list -c learnings -s "brief description of the learning" -l 3
   ```
   - Review top 3 results for similarity
   - Check if learning contradicts or enhances existing knowledge

4. **Decision Making**:
   - **No similar learning found** → Create new learning using `cxone-kb put`
   - **Similar learning found, enhancement** → Update existing learning using `cxone-kb put` with same entry ID
   - **Similar learning found, contradiction** → Report to user, don't update
   - **Already in repo docs** → Skip storage

5. **Report to User** (MANDATORY via GitHub comment):
   ```
   ### 🧠 Learning Opportunity Identified

   **Discovery**: [Brief description]

   **Validation Steps**:
   ✅ Verified not in `.github/copilot-instructions.md` or `.github/instructions/**`
   ✅ Searched knowledge base for similar learnings

   **Action Taken**:
   - [Created new learning | Updated existing learning | No action due to contradiction]

   **Details**: [Explanation of what was stored/updated and why]
   ```

6. **Storage** (autonomous in CI):
   ```bash
   # For new learnings - MUST include source_url
   cxone-kb put \
     -c learnings \
     -desc "Brief description of the learning" \
     -cont "$(cat memory/learnings/path/to/file.md)" \
     -t dx_platform \
     -d dx-platform \
     -cat code_quality \
     -w DX \
     -st github \
     -su https://github.com/BrandEmbassy/repo/pull/12345 \
     -r BrandEmbassy/repo

   # For updates (use same entry ID to update existing entry)
   cxone-kb put \
     -i existing-entry-id \
     -c learnings \
     -desc "Updated description" \
     -cont "$(cat memory/learnings/path/to/file.md)" \
     -t dx_platform \
     -d dx-platform \
     -cat code_quality \
     -w DX \
     -st github \
     -su https://github.com/BrandEmbassy/repo/pull/12345 \
     -r BrandEmbassy/repo
   ```

7. **Teams Notification** (REQUIRED after successful storage)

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
   - Wait for explicit approval before knowledge base upload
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

7. **Teams Notification** (REQUIRED after successful storage)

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
   - Wait for explicit approval before knowledge base upload

4. **Expiration Setting**:
   - Work with user to determine realistic expiration date
   - Set appropriate relevance period
   - Include review reminders if needed

5. **Teams Notification** (REQUIRED after successful storage)

### Teams Notification Templates

After successfully storing any record in the knowledge base, send a Teams notification using the `send-message-to-teams` skill:

#### For Learnings
**Title**: "🧠 Learning Stored in Knowledge Base"
**Color**: 0078D7 (blue)
**Message Template**:
```
**Learning Added**: [Brief title]

**Category**: [category]
**Project**: [project_context]
**Source**: [source_person or source_type]

**Summary**: [Full summary of what was stored, including key insights and context]

**Tags**: [comma,separated,tags]

[If GitHub link available:]
**Source**: [PR/Issue URL]
```
**Mentions**: jiri.bok@nice.com

#### For Work History
**Title**: "📝 Work History Logged in Knowledge Base"
**Color**: 28a745 (green)
**Message Template**:
```
**Task Completed**: [Task title]

**Type**: [task_type]
**Project**: [project]
**Difficulty**: [difficulty]
**Duration**: [duration_estimate]

**Summary**: [Full summary of completed work including objectives, approach, challenges, and solutions]

**Lessons Learned**: [Key insights]

[If JIRA available:]
**JIRA**: [jira_id]

[If PRs available:]
**PRs**: [pr_urls]
```
**Mentions**: jiri.bok@nice.com

#### For Temporary Information
**Title**: "⏰ Temporary Information Added to Knowledge Base"
**Color**: ffc107 (yellow)
**Message Template**:
```
**Information Added**: [Brief title]

**Category**: [category]
**Urgency**: [urgency]
**Expires**: [expected_expiry]
**Relevance**: [relevance_period]

**Summary**: [Full summary of the temporary information including context and action items]

**Status**: [status]

[If GitHub link available:]
**Source**: [PR/Issue URL]
```
**Mentions**: jiri.bok@nice.com

### Retrieving Memory

#### Searching for Relevant Knowledge
```bash
# Semantic search across all learnings
cxone-kb list -c learnings -s "description of current problem or context" -l 5

# Filter by category (valid: architecture, code_quality, infrastructure, release_planning)
cxone-kb list -c learnings -s "search terms" -cat code_quality -l 3
```

#### Checking Work History
```bash
# Find similar past work (note: filtering by project may require using domain or team flags)
cxone-kb list -c work_history -s "current task description" -l 3
```

#### Reviewing Temporary Information
```bash
# Check recent temporary info
cxone-kb list -c temporary_information -l 10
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

Storage command:
```bash
cxone-kb put \
  -c learnings \
  -desc "API Input Validation Best Practice" \
  -cont "$(cat memory/learnings/api-validation.md)" \
  -t dx_platform \
  -d dx-platform \
  -cat code_quality \
  -w DX \
  -st github \
  -su https://github.com/BrandEmbassy/platform-backend/pull/15432 \
  -r BrandEmbassy/platform-backend
```
```

### Work History Entry
```
Document: "Feature Toggle Removal - Thread Focus API

**Source**: https://github.com/BrandEmbassy/platform-backend/pull/19845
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

Storage command:
```bash
cxone-kb put \
  -c work_history \
  -desc "Feature Toggle Removal - Thread Focus API" \
  -cont "$(cat memory/work-history/thread-focus-api-removal.md)" \
  -t dx_platform \
  -d dx-platform \
  -cat infrastructure \
  -w DX \
  -st github \
  -su https://github.com/BrandEmbassy/platform-backend/pull/19845 \
  -r BrandEmbassy/platform-backend
```
```

## Collection Management

Collections in the dx-knowledge-base are managed through the backend service. The cxone-kb CLI tool provides access to the following collections:

### Available Collections (via cxone-kb CLI)
- **learnings** - Validated knowledge and insights for reuse
- **temporary_information** - Time-sensitive information with expiration
- **work_history** - Diary of completed work and challenges
- **dx_alerts** - DX Alert history / analysis
- **dx_major_incidents** - DX major incident records and post-mortems
- **dx_known_errors** - Daily chat error patterns (automated, read-only)
- **dx_swarms** - DX Swarms records
- **dx_helpsite** - DX Helpsite records

### Check Collection Status
```bash
# List entries in a collection
cxone-kb list -c learnings -l 10

# Count entries (use list with large limit and count results)
cxone-kb list -c learnings -l 1000 | grep -c "^Entry ID:"

# Preview recent entries
cxone-kb list -c learnings -l 5
```

This protocol enables Claude to build and maintain institutional memory using the cxone-kb CLI tool while ensuring knowledge quality and appropriate retention policies.
