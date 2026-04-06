# cxone-kb

CLI tool to interact with the dx-knowledge-base API, designed for both human use and AI agents (Claude).

## Why Use This Tool?

1. **Automatic validation**: Fields validated against API before submission, preventing errors
2. **Better error messages**: Validation errors show field-specific details and valid options
3. **Dynamic field choices**: Valid values fetched from API, staying in sync with backend
4. **Consistent authentication**: Uses GitHub tokens with proper JWT signing, auto-detects `gh` CLI
5. **Semantic search**: AI-powered semantic search for finding relevant knowledge
6. **Rich filtering**: Filter by collection, team, workstream, category, domain, verification status
7. **JSON output**: Easy parsing for automated workflows

## Installation

```bash
cd /home/jiri-bok/projects/dx-claude/tools/cxone-kb
npm install
npm run build
npm link  # Make globally available
```

Or use directly: `./dist/index.js <command>` or `cxone-kb <command>`

## Authentication

**Method 1: Pre-generated JWT token**
```bash
JWT_TOKEN=your-jwt-token-here
```

**Method 2: Generate JWT from GitHub token + secret**
```bash
GITHUB_TOKEN=your_github_token_here
DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET=your_jwt_secret_here
```

**Local convenience**: If `GITHUB_TOKEN` is not set, the tool automatically tries `gh auth token`. Just ensure you're authenticated with `gh auth login`.

**Token resolution order**: JWT_TOKEN → GITHUB_TOKEN → gh CLI

Optional:
```bash
DX_KNOWLEDGE_BASE_URL=https://dx-knowledge-base-eu1-qa.brandembassy.com  # defaults to QA
```

## Quick Start

### List entries with semantic search
```bash
cxone-kb list --search "feature toggle removal" --collection learnings --only-verified --limit 5
```

### Get available field options
```bash
cxone-kb fields  # Shows all valid teams, domains, categories, etc.
```

### Create/update entry
```bash
cxone-kb put \
  --collection learnings \
  --description "Feature toggle removal requires test snapshot updates" \
  --content "When removing feature toggles, all test snapshots need updating..." \
  --team dx \
  --category code-review \
  --source-url "https://github.com/BrandEmbassy/platform-backend/pull/12345"
```

### Get specific entry
```bash
cxone-kb get <entry-id>
```

### Delete entry
```bash
cxone-kb delete <entry-id>
```

### Verify/Reject entries
```bash
cxone-kb verify <entry-id>
cxone-kb reject <entry-id> --reason "Duplicate content"
```

## Common Use Cases

### Search for relevant knowledge
```bash
cxone-kb list --search "PHP coding standards" --collection learnings --only-verified
```

### Store code review learnings
```bash
cxone-kb put \
  --collection learnings \
  --description "Constructor visibility patterns in PHP" \
  --content "Use protected constructors when class is meant to be extended..." \
  --team dx \
  --category code-review \
  --repository "BrandEmbassy/platform-backend"
```

### Document completed work
```bash
cxone-kb put \
  --collection work_history \
  --description "Implemented AI Knowledge Base feature" \
  --content "Created semantic search with ChromaDB integration..." \
  --team dx \
  --workstream automation \
  --source-url "https://github.com/BrandEmbassy/jenkins-dashboard/pull/226"
```

### Store temporary information
```bash
cxone-kb put \
  --collection temporary_information \
  --description "Q4 2025 release plan" \
  --content "Steps: 1. Deploy to QA... 2. Verify health check..." \
  --expires-at "2025-12-31T00:00:00Z" \
  --team dx
```

## All List Options

```bash
cxone-kb list \
  -c, --collection <name>      # learnings, work_history, temporary_information, dx_alerts, dx_major_incidents
  -s, --search <query>          # Semantic search query
  -l, --limit <number>          # Max results (default: 50, max: 100)
  -o, --offset <number>         # Pagination offset (default: 0)
  -t, --team <name>             # Filter by team
  -d, --domain <name>           # Filter by domain
  -cat, --category <name>       # Filter by category
  -w, --workstream <name>       # Filter by workstream
  -st, --source-type <type>     # Filter by source type
  -v, --only-verified           # Only verified entries
  -j, --json                    # Output as JSON
  --verbose                     # Show full content
```

## All Put Options

```bash
cxone-kb put \
  -c, --collection <name>       # Required: learnings, work_history, temporary_information, dx_alerts, dx_major_incidents
  -desc, --description <text>   # Required: Short description
  -cont, --content <text>       # Required: Full markdown content
  -i, --id <id>                 # Optional: Entry ID (for updates)
  -t, --team <name>             # Optional: Team name
  -d, --domain <name>           # Optional: Domain name
  -cat, --category <name>       # Optional: Category name
  -w, --workstream <name>       # Optional: Workstream name
  -st, --source-type <type>     # Optional: Source type
  -su, --source-url <url>       # Optional: Source URL (GitHub PR/Issue)
  -r, --repository <name>       # Optional: Repository (e.g., BrandEmbassy/platform-backend)
  -e, --expires-at <date>       # Optional: Expiration date (ISO 8601)
  -j, --json                    # Output as JSON
```

## Field Validation

The tool validates fields **before** submitting to the API. When validation fails:

```
❌ Validation Errors:

  Invalid team: "wrong-team"
  Valid teams: dx, platform, channels, devops, qa

  Invalid collection: "bad-collection"
  Valid collections: learnings, work_history, temporary_information, dx_alerts, dx_major_incidents

Tip: Run cxone-kb fields to see all valid values.
Or use --no-validate to skip validation (not recommended).
```

Use `cxone-kb fields` to see all valid options before creating entries.

## Debug Mode

See full HTTP requests/responses:
```bash
cxone-kb --debug list --search "feature toggle"
```

Shows: method, URL, headers (masked tokens), request body, response status, response body

**Auto-logging for 500 errors:**
Server errors (HTTP 500+) are automatically logged with request/response details even without `--debug` flag. Response bodies are trimmed to 500 characters (200 for HTML) to avoid huge payloads.

## Insecure Mode (Development Only)

Disable SSL verification for local/test environments with self-signed certificates:
```bash
cxone-kb --insecure list  # or -k for short
cxone-kb --debug --insecure list  # Combine with debug
```

**⚠️ Warning**: Only use in development/testing. Never in production.

## Global Flags

All commands support these global flags:
- `--debug` - Show HTTP request/response details
- `--insecure` / `-k` - Disable SSL verification (dev/test only)
- `--no-color` - Disable colored output (auto-enabled in CI and when run by Claude)
- `--help` / `-h` - Show command-specific help

**Auto-detection of environments:**
Colors are automatically disabled when:
- Running in CI environments (`CI=true` or `GITHUB_ACTIONS=true`)
- Executed by Claude Code (`CLAUDECODE=1`)
- `NO_COLOR` environment variable is set (standard convention)

This ensures clean, parseable output in automated environments without requiring explicit flags.

## Help

Every command has detailed help:
```bash
cxone-kb --help              # General help
cxone-kb list --help         # List command options
cxone-kb put --help          # Put command options
cxone-kb fields --help       # Fields command options
```

## Best Practices

1. **Search before creating** - Avoid duplicates
2. **Use semantic search** - Describe what you're looking for, not just keywords
3. **Filter by verified** - Use `--only-verified` for production
4. **Include metadata** - Always add team, category, source URL for better organization
5. **Check validation** - Read error messages and use `cxone-kb fields` to see valid options
6. **Use JSON mode** - For programmatic processing, add `--json` flag

## Architecture

- **src/index.ts** - CLI entry point with Commander.js
- **src/api.ts** - API client with validation and error handling
- **src/auth.ts** - JWT token generation and GitHub token resolution
- **src/utils.ts** - Display utilities, formatters, and validation
