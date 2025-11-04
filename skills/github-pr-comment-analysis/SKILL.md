---
name: "GitHub: PR Comment Analysis"
description: "Efficiently analyze GitHub pull request review comments to extract context-specific technical insights and reviewer patterns while optimizing token usage"
when_to_use: "When analyzing reviewer patterns, extracting technical insights from code reviews, or building knowledge from PR feedback"
allowed-tools: "mcp__github__search_pull_requests, mcp__github__pull_request_read, mcp__chroma__chroma_add_documents, Write, AskUserQuestion"
---

# Efficient PR Comment Analysis Protocol

## Purpose
Safe and token-efficient method to analyze GitHub pull request review comments from specific reviewers, focusing on extracting context-specific technical insights.

## Problem Statement
Large pull requests cause "API Error: 400 Input is too long for requested model" when retrieving review comments. Need systematic approach to find small, manageable PRs with meaningful review feedback.

## Strategy: Target Small PRs with Review Comments First

### Step 1: Search for Small PRs with Specific Reviewer (PREFERRED API)
```bash
# Use search_pull_requests (5x more token-efficient than list_pull_requests)
mcp__github__search_pull_requests(
  query: "repo:OWNER/REPO reviewed-by:REVIEWER_HANDLE -author:REVIEWER_HANDLE is:closed comments:>0",
  sort: "updated",
  perPage: 15  # Reasonable batch size with efficient search API
)
```

**Critical API Choice**: **Always use `search_pull_requests` over `list_pull_requests`**
- `search_pull_requests`: ~8-12k tokens for 15 PRs (compact format)
- `list_pull_requests`: ~24k tokens for 5 PRs (verbose with full repo metadata)

**Key Optimizations**:
- Add `comments:>0` to filter out PRs without any review comments
- Use moderate `perPage` (10-15) - search API is much more efficient
- Consider adding date range filters like `updated:>2025-09-01` for recent PRs

### Step 2: Pre-Filter Using PR Metadata (CRITICAL OPTIMIZATION)
Before requesting review comments, check PR metadata first:

```bash
mcp__github__pull_request_read(owner, repo, pullNumber, method="get")
```

**Filter by these metrics** (in order of importance):
1. **`review_comments` count**: Skip if 0 (no review comments exist)
2. **`additions` + `deletions`**: Skip if > 500 lines total
3. **`changed_files`**: Skip if > 10 files
4. **Bot detection**: Check if all comments are from bots (user.type === "Bot")

**Size Priority Order**:
- **XS size**: < 100 lines, < 5 files (highest priority)
- **S size**: < 300 lines, < 8 files (good candidates)
- **M size**: < 500 lines, < 10 files (proceed with caution)

### Step 3: Smart Comment Retrieval

#### 3a. Batch Process Small PRs
```bash
# Process 5-8 small PRs per session for pattern recognition
for pr in filtered_small_prs[:8]:
    if pr.review_comments > 0 and pr.additions + pr.deletions < 300:
        comments = mcp__github__pull_request_read(owner, repo, pr.number, method="get_review_comments")
        analyze_patterns(comments, target_reviewer)
```

#### 3b. Filter Human vs Bot Comments
After retrieving comments, immediately filter:
- Skip comments from `user.type === "Bot"` (Copilot, automated reviewers)
- Focus on comments from target reviewer
- Look for multi-comment discussions (higher value insights)

### Step 4: Token-Safe Retrieval Pattern

#### Batch Processing
- Process 10-15 PRs per session (using efficient search API)
- If any single PR fails with token error, skip and move to next
- Keep running list of successfully analyzed PRs

#### Token Budget Breakdown (200k total session budget)
- **PR search phase**: ~40k tokens (search + metadata + comments retrieval)
- **Initial analysis phase**: ~100k tokens total (pattern extraction + documentation)
- **User interaction phase**: ~100k tokens remaining (user review + Chroma uploads + refinements)

#### Early Exit Conditions
- If response > 20k tokens estimated, skip that PR
- If API returns 400 error, immediately move to next PR
- If no review comments found, skip to next PR

## Filtering Criteria for High-Value PRs

### Target PR Types (likely to have meaningful review feedback):
- Bug fixes in core components
- Refactoring PRs
- Code quality improvements
- Performance optimizations
- Security fixes

### Skip PR Types (likely too large or generic):
- Feature additions (often large)
- Migration PRs (often massive)
- Dependency updates
- Generated code changes
- PRs with "WIP" or "Draft" in title

## Pattern Extraction Guidelines

### Core Principles for Pattern Documentation

#### 1. Frequency Threshold (CRITICAL)
- **Minimum 3 occurrences**: Only document patterns that appear at least 3 times across multiple PR comments
- **Cross-PR analysis**: Look for patterns across different pull requests, not just within a single PR
- **Same reviewer consistency**: Focus on patterns from the same reviewer to understand their specific expertise

#### 2. Context-Specific Focus (IGNORE GENERIC RULES)
- **Skip general coding style**: Ignore comments about basic formatting, indentation, PSR standards, or universal best practices
- **Target situational guidance**: Focus on how reviewers handle **specific scenarios** or **domain problems**
- **Domain expertise**: Capture insights about particular technologies, architectural decisions, or business logic patterns

#### 3. Quality Over Quantity
- **Expert reasoning**: Include the reviewer's **reasoning** behind suggestions, not just the suggestions themselves
- **Actionable insights**: Each pattern should provide clear guidance for similar future situations

### What to Look For (High-Value Patterns):
1. **Context-Specific Solutions** - "When handling array processing chains with 3+ operations, prefer foreach over array_map→array_filter→array_values"
2. **Domain-Specific Guidance** - "For feature toggle reads in loops, extract the check outside the loop for performance"
3. **Architecture Decisions** - "When middleware belongs to a specific endpoint namespace, verify it matches actual usage scope"
4. **Technology-Specific Optimizations** - "For logging with repeated context arrays, extract into helper methods"
5. **Business Logic Patterns** - "When implementing exception handling for API responses, preserve stack traces by rethrowing with original cause"

### What to Ignore (Low-Value Comments):
- **Generic formatting**: "Add spaces around operators", "Use consistent indentation"
- **Universal best practices**: "Use descriptive variable names", "Add comments to complex logic"
- **Basic language rules**: "Use type hints", "Follow PSR standards", "Make classes final"
- **One-off suggestions**: Comments that appear only once or twice
- **Tool-specific fixes**: "Fix PHPStan errors", "Apply ECS formatting"
- **Simple approvals**: "LGTM", "Looks good", basic thumbs up reactions

### Pattern Recognition Requirements:
- **Minimum 3+ occurrences**: Same type of issue discussed repeatedly across multiple comments/PRs
- **Context-specific**: Not general rules but specific situational guidance
- **Expert reasoning**: Direct quotes explaining the "why" behind suggestions
- **Code examples**: Actual before/after code snippets showing the pattern
- **Recurring themes**: Evidence this represents consistent reviewer philosophy for specific scenarios

### Example of High-Quality Pattern
See `memory/code-reviews/platform-backend/petr-zdenek/functional-programming-chain-optimization.md` for an excellent example of how such documents should be structured - it shows:
- Clear context and problem pattern
- Before/after code examples
- Expert reasoning with direct quotes
- When to apply the pattern
- Specific benefits and use cases

## Example Analysis Workflow

```bash
# 1. Get manageable PR list with pre-filtering (using efficient search API)
search_results = mcp__github__search_pull_requests(
  query: "repo:OWNER/REPO reviewed-by:REVIEWER_HANDLE -author:REVIEWER_HANDLE is:closed comments:>0",
  perPage: 15  # Reasonable batch with search API efficiency
)

# 2. Pre-filter by metadata before requesting comments:
for pr in search_results[:15]:
    pr_details = mcp__github__pull_request_read(owner, repo, pr.number, method="get")

    # Skip if no review comments or too large
    if pr_details.review_comments == 0 or pr_details.additions + pr_details.deletions > 500:
        continue

    # Safe to get comments - pre-filtered for size and comment existence
    comments = mcp__github__pull_request_read(owner, repo, pr.number, method="get_review_comments")

    # Filter human vs bot comments
    human_comments = filter_human_comments(comments, target_reviewer=REVIEWER_HANDLE)

    if human_comments:
        analyze_review_patterns(human_comments, reviewer=REVIEWER_HANDLE)
```

## Pattern Documentation Workflow

### Step 1: Pattern Analysis and Identification
After collecting PR comments, analyze for patterns that meet the criteria:
- Appear 3+ times across different PRs
- Are context-specific (not generic style rules)
- Include expert reasoning from the reviewer

### Step 2: Create Local Documentation Files
**IMPORTANT**: Always create local .md files BEFORE uploading to Chroma

#### File Structure
```
memory/code-reviews/<repository>/<github-username>/
├── pattern-name-1.md
├── pattern-name-2.md
└── reviewer-overview.md
```

#### Naming Conventions
- **Repository**: Use actual repo name (e.g., `platform-backend`, `channel-integrations`)
- **GitHub username**: Use reviewer's GitHub handle (e.g., `petr-zdenek`, `vojtech-havranek`)
- **Pattern files**: Use kebab-case descriptive names (e.g., `functional-programming-chain-optimization.md`)

### Step 3: User Review Process
1. **Create the .md file locally** in the correct directory structure
2. **Ask user to review** the document before any Chroma operations
3. **Wait for user approval** - do not proceed without explicit confirmation
4. **Make any requested changes** based on user feedback

### Step 4: Chroma Integration (Only After User Approval)
Only after user has reviewed and approved the local .md file:
1. Upload to the `code_reviews` collection in Chroma
2. Use consistent metadata tags for searchability
3. Link related patterns through keywords

### Document Template Structure
Follow this template (based on `functional-programming-chain-optimization.md`):

```markdown
# [Pattern Name] - [Reviewer Name] Review Pattern

## Context
**Reviewer**: [Full Name] ([github-username])
**Source**: [PR numbers or range]
**Date**: [Analysis date]
**Domain**: [Technology/Area, e.g., PHP, Architecture, Performance]

## Problem Pattern
[Describe the specific situation/code pattern that triggers this review feedback]

## Before (Problematic Code)
```[language]
// Example of code that triggers the reviewer's feedback
```

## After (Reviewer's Suggestion)
```[language]
// Example of the reviewer's preferred approach
```

## Expert Reasoning
> '[Direct quote from reviewer explaining WHY]'

**Key Insights**:
- [Benefits of the suggested approach]
- [When this pattern applies]
- [Context clues that indicate this solution is needed]

## When to Apply
- [Specific conditions when this pattern is relevant]
- [Scenarios where this approach provides value]

## Context
- [Which PRs this appeared in]
- [What type of code changes trigger this feedback]
- [Why this pattern matters for the project]

## Keywords
[comma-separated keywords for searchability]
```

## Success Metrics

### Quantitative Goals:
- **Process 10-15 small PRs per session** using efficient search API (~40k tokens for search phase)
- **Complete initial analysis within 100k tokens** (search + pattern extraction + documentation)
- **Extract 3-5 high-value patterns** that meet the 3+ occurrence threshold
- **Achieve 70%+ pattern quality ratio** (patterns with 3+ occurrences / total patterns identified)
- **Reserve 100k tokens** for user interactions and Chroma uploads

### Quality Indicators:
- **Frequency threshold met**: Each pattern appears 3+ times across different PRs/comments
- **Context-specific insights**: Not generic advice but specific technical scenarios
- **Expert reasoning included**: Direct quotes explaining the "why" behind suggestions
- **Code examples provided**: Real before/after snippets demonstrating the pattern
- **User review completed**: All documents reviewed and approved before Chroma upload

### Documentation Process Success:
- **Local files created first**: 100% of patterns documented locally before Chroma upload
- **User approval obtained**: No documents uploaded to Chroma without explicit user approval
- **Template compliance**: All documents follow the structured template format
- **Proper file organization**: Correct directory structure (`memory/code-reviews/<repo>/<username>/`)

### Efficiency Measures:
- **API choice optimization**: Always use `search_pull_requests` (5x more efficient than `list_pull_requests`)
- **Pre-filtering success**: >70% of analyzed PRs contain relevant review comments
- **Bot comment filtering**: <10% of analyzed comments from automated reviewers
- **Token budget adherence**:
  - Search phase ≤40k tokens
  - Total analysis ≤100k tokens
  - Reserve 100k for user interaction + Chroma uploads
- **Size targeting**: >80% of analyzed PRs are XS/S size
- **Pattern recognition quality**: Focus on reviewer's consistent philosophy for specific scenarios, not general rules

## Fallback Strategies
- If all recent PRs are too large, search older/smaller PRs
- If specific reviewer has no small PRs, try different reviewers
- If repository has no small PRs, try different repositories
- Use PR file lists to estimate size before comment retrieval
