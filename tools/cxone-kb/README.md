# cxone-kb

CLI tool to interact with the dx-knowledge-base API.

## Installation

```bash
cd /home/jiri-bok/projects/dx-claude/tools/cxone-kb
npm install
npm run build
```

To make the CLI available globally:

```bash
npm link
```

Or use it directly from the project:

```bash
./dist/index.js <command>
```

## Environment Variables

Create a `.env` file or set these environment variables:

```bash
# Required - Authentication (choose one method):

# Method 1: Pre-generated JWT token
# JWT_TOKEN=your-jwt-token-here

# Method 2: Generate JWT from GitHub token and secret
GITHUB_TOKEN=your_github_token_here
DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET=your_jwt_secret_here

# Optional (defaults to QA)
DX_KNOWLEDGE_BASE_URL=https://dx-knowledge-base-eu1-qa.brandembassy.com
```

**Authentication Notes**:
- `DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET` is the JWT signing secret used in CI environments (set as repository/organization secret)
- Locally, you can use `JWT_SECRET` as an alias for convenience
- **Local convenience**: If `GITHUB_TOKEN` is not set, the tool will automatically try to get it from `gh` CLI (`gh auth token`). Just make sure you're authenticated with `gh auth login`.
- **Token resolution order**:
  1. `JWT_TOKEN` env var (pre-generated, bypasses GitHub token requirement)
  2. `GITHUB_TOKEN` or `REACT_APP_GITHUB_API_TOKEN` env vars
  3. `gh` CLI (automatic fallback for local development)

```

## Usage

### List Entries

List all knowledge entries:
```bash
cxone-kb list
```

List entries from a specific collection:
```bash
cxone-kb list --collection learnings
```

Semantic search with filters:
```bash
cxone-kb list \
  --collection learnings \
  --search "semantic search for fruit" \
  --limit 5 \
  --offset 0 \
  --team dx \
  --workstream automation \
  --only-verified
```

All list options:
```bash
cxone-kb list \
  -c, --collection <name>      # learnings, work_history, temporary_information
  -s, --search <query>          # Semantic search query
  -l, --limit <number>          # Max results (default: 50)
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

### Get Single Entry

Get a specific entry by ID:
```bash
cxone-kb get <entry-id>
```

Get entry as JSON:
```bash
cxone-kb get <entry-id> --json
```

### Create/Update Entry

Create a new entry:
```bash
cxone-kb put \
  --collection learnings \
  --description "How to implement semantic search" \
  --content "Semantic search allows finding relevant documents..." \
  --team dx \
  --workstream automation \
  --category documentation
```

Update an existing entry:
```bash
cxone-kb put \
  --id <entry-id> \
  --collection learnings \
  --description "Updated description" \
  --content "Updated content..."
```

All put options:
```bash
cxone-kb put \
  -c, --collection <name>       # Required: Collection name
  -desc, --description <text>   # Required: Short description
  -cont, --content <text>       # Required: Full content
  -i, --id <id>                 # Optional: Entry ID (for updates)
  -t, --team <name>             # Optional: Team name
  -d, --domain <name>           # Optional: Domain name
  -cat, --category <name>       # Optional: Category name
  -w, --workstream <name>       # Optional: Workstream name
  -st, --source-type <type>     # Optional: Source type
  -su, --source-url <url>       # Optional: Source URL
  -r, --repository <name>       # Optional: Repository (e.g., BrandEmbassy/platform-backend)
  -e, --expires-at <date>       # Optional: Expiration date (ISO 8601)
  -j, --json                    # Output as JSON
```

### Delete Entry

Delete an entry by ID:
```bash
cxone-kb delete <entry-id>
```

### Verify Entry

Verify an unverified entry:
```bash
cxone-kb verify <entry-id>
```

### Reject Entry

Reject an entry with a reason:
```bash
cxone-kb reject <entry-id> --reason "Duplicate content"
```

### Get Available Fields

Get all available field choices for forms:
```bash
cxone-kb fields
```

This displays all valid values for:
- Collections (learnings, work_history, temporary_information)
- Teams
- Domains
- Categories
- Workstreams
- Source types

Output as JSON for parsing:
```bash
cxone-kb fields --json
```

### List Filter Options (Alias)

You can also use the `list-filter-options` command or its shorter alias:
```bash
cxone-kb list-filter-options
# or
cxone-kb options
```

### List Collections

List all available collections:
```bash
cxone-kb collections
```

### Debug Mode

Enable debug mode to see HTTP requests and responses:
```bash
cxone-kb --debug list --search "feature toggle"
```

Debug mode shows:
- Full HTTP request details (method, URL, headers, body)
- Full HTTP response details (status, headers, body)
- Authorization tokens are masked for security

This is useful for:
- Troubleshooting API issues
- Understanding what data is being sent/received
- Debugging authentication problems

### Insecure Mode (Disable SSL Verification)

For development/testing with self-signed certificates, you can disable SSL verification:
```bash
cxone-kb --insecure list
# or use the short form
cxone-kb -k list
```

**⚠️ Warning:** Only use this flag in development/testing environments. Never use it in production as it makes connections vulnerable to man-in-the-middle attacks.

Combine with debug mode to troubleshoot SSL issues:
```bash
cxone-kb --debug --insecure list --search "test"
```

## For AI Agents (Claude)

This CLI tool is designed to be used by AI agents like Claude instead of directly accessing ChromaDB via MCP. The tool provides:

1. **Automatic validation**: Fields are validated against API choices before submission (can be disabled with `--no-validate`)
2. **Clear validation errors**: When validation fails, the tool outputs detailed error messages with field names and specific issues
3. **Dynamic field choices**: Valid values are fetched from the API, so the tool stays in sync with backend changes
4. **Robust error handling**: Network errors, authentication issues, and API errors are properly displayed
5. **Helpful output**: Both human-readable and JSON output modes for different use cases
6. **Comprehensive help**: Use `--help` on any command to see available options

### Example: Field Validation

The tool automatically validates fields against the API's `/api/v1/knowledge-fields` endpoint before submitting. When validation fails, you'll see:

```
❌ Validation Errors:

  Invalid team: "invalid-team"
  Valid teams: dx, platform, channels, devops, qa

  Invalid collection: "wrong-collection"
  Valid collections: learnings, work_history, temporary_information

Tip: Run cxone-kb list-filter-options to see all valid values.
Or use --no-validate to skip validation (not recommended).
```

This provides:
- **Immediate feedback** without making unnecessary API calls
- **Clear error messages** showing exactly what's wrong and what the valid options are
- **Helpful tips** pointing to the `list-filter-options` command

This allows Claude to adjust the payload and retry with correct values.

### Example Workflows

**Search for relevant knowledge:**
```bash
cxone-kb list --search "PHP feature toggles" --collection learnings --only-verified --limit 3
```

**Create a new learning:**
```bash
cxone-kb put \
  --collection learnings \
  --description "Feature toggle removal best practices" \
  --content "When removing feature toggles from platform-backend..." \
  --team dx \
  --category best-practices
```

**Get field options before creating:**
```bash
# Human-readable format (recommended)
cxone-kb list-filter-options

# Or get raw JSON for parsing
cxone-kb fields | jq '.fields.team.choices'
```

## Development

Run in development mode:
```bash
npm run dev -- list --help
```

Build the project:
```bash
npm run build
```

Run tests (TODO):
```bash
npm test
```

## Architecture

- **src/index.ts** - Main CLI entry point with Commander.js
- **src/api.ts** - API client for dx-knowledge-base
- **src/auth.ts** - JWT token generation
- **src/utils.ts** - Display utilities and formatters

## Error Handling

The tool provides detailed error messages for:
- Missing environment variables
- Authentication failures
- Validation errors (with field-specific details)
- Network errors
- API errors

All errors are displayed in a user-friendly format with color coding and clear instructions.

## License

MIT
