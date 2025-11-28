---
name: "Use CXOne Knowledge Base CLI"
description: "Interact with dx-knowledge-base using the cxone-kb CLI tool for CRUD operations on knowledge entries"
when_to_use: "When you need to list, retrieve, create, update, or delete knowledge base entries via CLI"
allowed-tools: "*"
---

# Use CXOne Knowledge Base CLI

## Purpose

Interact with the dx-knowledge-base API using the `cxone-kb` CLI tool. This tool enables listing, retrieving, creating, updating, and deleting knowledge entries from various collections (learnings, work_history, temporary_information).

## When to Use This Skill

- Store learnings or institutional knowledge
- Retrieve existing knowledge entries
- Update or delete knowledge entries
- Query knowledge base with filters
- Works in both **local** and **CI** environments

## Environment Setup

### Local Development

Required environment variables:
```bash
# Authentication (choose one):
JWT_TOKEN="eyJ..."                    # Pre-generated JWT token, OR
GITHUB_TOKEN="ghp_..."                # GitHub token (generates JWT at runtime)
JWT_SECRET="your-secret"              # Required if using GITHUB_TOKEN

# API Configuration
DX_KNOWLEDGE_BASE_URL="https://dx-knowledge-base.brandembassy.test"  # Optional, defaults to QA
KB_COLLECTION="learnings"              # Optional, defaults to 'learnings'

# SSL (for local HTTPS without valid cert)
--insecure                            # CLI flag to disable SSL verification
```

**Local Convenience**: If `GITHUB_TOKEN` is not set, the tool automatically tries to get it from `gh` CLI (`gh auth token`). This means you only need to set `JWT_SECRET` locally if you're authenticated with `gh auth login`.

### CI Environment (GitHub Actions)

In CI, the environment is automatically configured:
- `GITHUB_TOKEN` is available from GitHub App token
- `DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET` must be set as repository/org secret
- `DX_KNOWLEDGE_BASE_URL` defaults to QA (https://dx-knowledge-base-eu1-qa.brandembassy.com)

No additional setup needed in CI - just use the tool directly:
```bash
cxone-kb list
cxone-kb delete entry-12345
```

## Core Operations

### 1. List Knowledge Entries

List entries with optional filters:

```bash
# Basic list (default: learnings collection, limit 50)
cxone-kb list

# List with limit and collection
cxone-kb list -c learnings -l 10

# Semantic search
cxone-kb list -s "feature toggle removal"

# Filter by team, domain, category
cxone-kb list -t dx -d dx-platform -cat code_quality

# Only verified entries
cxone-kb list -v

# JSON output for parsing
cxone-kb list -l 5 -j
```

**Available filters:**
- `-c, --collection` - Collection name (learnings, work_history, temporary_information)
- `-s, --search` - Semantic search query
- `-l, --limit` - Number of results (default: 50)
- `-o, --offset` - Pagination offset
- `-t, --team` - Filter by team
- `-d, --domain` - Filter by domain
- `-cat, --category` - Filter by category
- `-w, --workstream` - Filter by workstream (DX, AOR, ESC)
- `-st, --source-type` - Filter by source type
- `-v, --only-verified` - Show only verified entries
- `-j, --json` - Output as JSON

### 2. Get Single Entry

Retrieve a specific entry by ID:

```bash
# Get entry from default collection (learnings)
cxone-kb get entry-12345

# Get from specific collection
cxone-kb get entry-67890 -c work_history

# JSON output
cxone-kb get entry-12345 -j
```

### 3. Create/Update Entry (Upsert)

Create new or update existing entry:

```bash
# Create new entry (ID auto-generated)
cxone-kb put \
  -c learnings \
  -desc "Feature toggle removal process" \
  -cont "Complete guide to safely removing feature toggles..." \
  -t dx \
  -d dx-platform \
  -cat process \
  -w DX \
  -r BrandEmbassy/platform-backend

# Update existing entry (provide ID)
cxone-kb put \
  -i entry-12345 \
  -c learnings \
  -desc "Updated description" \
  -cont "Updated content..."

# With source information
cxone-kb put \
  -c learnings \
  -desc "Kibana query patterns" \
  -cont "Useful Kibana queries for debugging..." \
  -st confluence \
  -su https://confluence.example.com/page/123
```

**Required fields:**
- `-c, --collection` - Collection name
- `-desc, --description` - Short description
- `-cont, --content` - Full content

**Optional fields:**
- `-i, --id` - Entry ID (for updates)
- `-t, --team` - **Team name** (single value like `dx`, `platform`, etc. - NOT tags!)
- `-d, --domain` - Domain name
- `-cat, --category` - Category
- `-w, --workstream` - Workstream (DX, AOR, ESC)
- `-st, --source-type` - Source type (github, confluence, teams, etc.)
- `-su, --source-url` - Source URL
- `-r, --repository` - Repository (e.g., BrandEmbassy/platform-backend)

**⚠️ Note**: There is NO `--tags` or `-tags` parameter. Use `-cat` for category and metadata fields for classification.

### 4. Delete Entry

Delete a knowledge entry:

```bash
# Delete from default collection (learnings)
cxone-kb delete entry-12345

# Delete from specific collection
cxone-kb delete entry-67890 -c work_history
```

## Additional Commands

### List Available Collections

```bash
cxone-kb collections
```

### View Field Options

```bash
# See all valid values for filters
cxone-kb fields

# Or alias
cxone-kb options
```

## Complete Examples

### Example 1: Store Learning After Code Review

```bash
cxone-kb put \
  -c learnings \
  -desc "Always use readonly constructor properties in Symfony controllers" \
  -cont "Controllers should use readonly constructor properties for dependency injection..." \
  -t dx \
  -d dx-platform \
  -cat code_quality \
  -w DX \
  -r BrandEmbassy/platform-backend \
  -st github \
  -su https://github.com/BrandEmbassy/platform-backend/pull/12345
```

### Example 2: Document Work Completed

```bash
cxone-kb put \
  -c work_history \
  -desc "Implemented DELETE endpoint for knowledge base" \
  -cont "Added full CRUD support to dx-knowledge-base API with DELETE endpoint..." \
  -t dx \
  -d dx-platform \
  -w DX
```

### Example 3: Find and Delete Outdated Entry

```bash
# Search for entry
cxone-kb list -s "old process" -l 5

# Review entry
cxone-kb get entry-12345

# Delete if outdated
cxone-kb delete entry-12345
```

## Debugging

Enable debug mode to see HTTP requests/responses:

```bash
cxone-kb --debug list -l 5
```

**⚠️ IMPORTANT - Retry with Debug Flag**:
If your first attempt fails with an unclear error (especially 500 errors), **ALWAYS retry with the `--debug` flag** to see the full HTTP request/response details:

```bash
# First attempt failed? Retry with debug:
cxone-kb --debug put -c learnings -desc "..." -cont "..."
```

This will show you:
- Exact request body sent to API
- Response status and error details
- Whether validation ran and passed/failed

## Best Practices

1. **Use semantic search** - Search by concepts, not just keywords
2. **Specify collections** - Always use `-c` flag to be explicit
3. **Add source URLs** - Include `--source-url` for traceability
4. **Verify before delete** - Use `get` to review before `delete`
5. **Use JSON for parsing** - Add `-j` flag when processing output

## Common Issues

**"No response from server"**
- Add `--insecure` flag for local development with self-signed certs
- Check `DX_KNOWLEDGE_BASE_URL` is set correctly

**"JWT_SECRET not found"**
- Local: Set `JWT_SECRET` environment variable
- CI: Ensure `DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET` is configured as secret

**"GitHub token not found"**
- Local: Set `GITHUB_TOKEN` environment variable
- CI: Should be automatically available from GitHub App
