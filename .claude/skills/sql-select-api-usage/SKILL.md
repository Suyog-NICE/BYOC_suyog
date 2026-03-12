---
name: "SQL Select API Usage"
description: "Execute SQL queries against Digital environments using php-sql-select API for tenant information and database investigation"
when_to_use: "When querying databases in Digital environments for tenant lookup, business data investigation, or database verification"
allowed-tools: "Bash"
---

# SQL Select API Usage

## CRITICAL: Environment URL Rules

**`environments.yml` is the SINGLE SOURCE OF TRUTH for all SQL Select endpoints.**

1. **ALWAYS** fetch the `sqlSelect` URL from `developers-manifest/devops/environments.yml` for the target environment
2. **NEVER** guess, construct, modify, or improvise alternative hostnames or URLs
3. **NEVER** try a different host if the one from `environments.yml` doesn't work
4. If a connection fails, **show troubleshooting recommendations to the user** — do NOT attempt to find or use a different URL

**If the URL from `environments.yml` doesn't work**, follow the troubleshooting section below. The problem is connectivity (SSH tunnel, VPN, network), not the URL itself.

## TL;DR

Execute read-only SQL queries against Digital environment databases using internal DNS hostnames from `developers-manifest/devops/environments.yml`.

**Quick Start**:
1. Fetch the `sqlSelect` URL from `environments.yml` for your target environment — this is the **only** URL you may use
2. Verify SSH tunnel is active (or ask user to establish it)
3. **GET** the endpoint to discover available hosts and databases
4. POST JSON with `query`, `database`, `host` parameters

## API Access

**Endpoint**: Use internal hostname from `environments.yml` `sqlSelect` field

### GET - Discover Available Hosts & Databases

Send a GET request to the endpoint to list all available hosts and their databases. **Use this first** when you don't know which database or host to query.

```bash
curl -k -s "https://<SQLSELECT_URL>/"
```

**Response**: Array of host objects with their available databases
```json
[
    {
        "host": "platform",
        "databases": ["be_com", "performance_schema"]
    },
    {
        "host": "channels",
        "databases": [
            "channels_integration_chat",
            "channels_integration_email",
            "channels_integration_facebook",
            "channels_integration_whatsapp",
            "..."
        ]
    },
    {
        "host": "botBuilder",
        "databases": ["chatbot", "marketplace", "rasa_management_api", "performance_schema"]
    }
]
```

### POST - Execute SQL Query

```bash
curl -k -X POST 'https://<SQLSELECT_URL>/' \
  -H "Content-Type: application/json" \
  -d '{
    "query": "SELECT * FROM table_name LIMIT 10",
    "database": "be_com",
    "host": "platform"
  }'
```

**Response**: Array of objects
```json
[
  { "column1": "value1", "column2": "value2" }
]
```

### Schema Discovery Queries

In addition to `SELECT`, the API supports `SHOW TABLES` and `DESCRIBE` for schema discovery:

```bash
# List all tables in a database
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SHOW TABLES", "database": "be_com", "host": "platform"}'

# Get column details for a specific table
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "DESCRIBE be_brands", "database": "be_com", "host": "platform"}'
```

**SHOW TABLES response**:
```json
[
    {"Tables_in_be_com": "be_brands"},
    {"Tables_in_be_com": "be_channels"},
    {"Tables_in_be_com": "be_users"}
]
```

**DESCRIBE response**:
```json
[
    {"Field": "brands_id", "Type": "int unsigned", "Null": "NO", "Key": "PRI", "Default": null, "Extra": "auto_increment"},
    {"Field": "name", "Type": "varchar(255)", "Null": "YES", "Key": "", "Default": null, "Extra": ""}
]
```

## Configuration

**Source**: `BrandEmbassy/developers-manifest/devops/environments.yml`

### How to Resolve the Correct URL

**Step 1**: Fetch `environments.yml` from GitHub:
```bash
gh api repos/BrandEmbassy/developers-manifest/contents/devops/environments.yml --jq '.content' | base64 -d > /tmp/environments.yml
```

**Step 2**: Find your target environment by its key. Environment keys follow these patterns:
- Lower environments: `ic-na1-dev`, `ic-na1-test`, `ic-na1-staging`, `ic-na1-perf`, `vf-prepro`
- Production: `ic-na1-prod`, `ic-eu1-prod`, `ic-au1-prod`, `ic-uk1-prod`, `ic-ca1-prod`, `ic-jp1-prod`, `ic-ae1-prod`, `ic-jo1-prod`, `ic-kr1-prod`, `vf-prod`, etc.
- Sovereign: `ic-ausov1-au2-prod`, `ic-eusov1-eu2-prod`, `ic-uksov1-uk2-prod`

**Step 3**: Extract the `sqlSelect` URL from the environment entry — this is the **only** URL you are allowed to use.

**Step 4**: Extract the `sshTunnel` field and verify the tunnel is active (check the port number).

**Example - NA1 DEV**:
```yaml
sqlSelect: https://do-de-sql-select.digeng.dev.internal:10001
sshTunnel: ssh <user>@34.212.153.83 -A -L 10001:do-de-web-utils:443
```

```bash
# Verify tunnel is active (port from sshTunnel)
lsof -i :10001

# If tunnel not active, ask user to establish SSH tunnel

# Query API using sqlSelect URL (EXACTLY as found in environments.yml)
curl -k -X POST 'https://do-de-sql-select.digeng.dev.internal:10001/' \
  -H "Content-Type: application/json" \
  -d '{"query": "...", "database": "be_com", "host": "platform"}'
```

### IMPORTANT: Do NOT modify the URL

The `sqlSelect` URL from `environments.yml` must be used exactly as-is:
- Do NOT change the hostname
- Do NOT change the port
- Do NOT try to resolve it to an IP address
- Do NOT substitute it with a URL from a different environment
- Do NOT construct URLs by guessing the pattern from other environments

## Discovery Workflow

When asked to query a specific database and you don't know which host or database name to use, follow this workflow:

### Step 1: Discover hosts and databases
```bash
curl -k -s "https://<SQLSELECT_URL>/" | jq '.'
```
This returns all available hosts and their databases. Use this to find the correct `host` and `database` values.

### Step 2: List tables in the target database
```bash
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SHOW TABLES", "database": "<DATABASE>", "host": "<HOST>"}'
```

### Step 3: Inspect table schema
```bash
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "DESCRIBE <TABLE_NAME>", "database": "<DATABASE>", "host": "<HOST>"}'
```

### Step 4: Query the data
```bash
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SELECT ... FROM <TABLE_NAME> WHERE ... LIMIT 10", "database": "<DATABASE>", "host": "<HOST>"}'
```

## Available Hosts and Databases

**Note**: Use `GET /` to get the live, up-to-date list. The listing below is a reference snapshot.

### `platform` - Platform backend
- `be_com` - Main platform database (brands, users, channels, configuration)

### `channels` - Channel integrations
One database per integration type, named `channels_integration_<type>`:
- `channels_integration_chat`, `channels_integration_email`, `channels_integration_facebook`, `channels_integration_whatsapp`, `channels_integration_instagram`, `channels_integration_instagramdirect`, `channels_integration_twitter`, `channels_integration_viber`, `channels_integration_telegram`, `channels_integration_line`, `channels_integration_linkedin`, `channels_integration_slack`, `channels_integration_microsoftteams`, `channels_integration_googlebusinessmessages`, `channels_integration_googleplay`, `channels_integration_googleplaces`, `channels_integration_youtube`, `channels_integration_appleappsreviews`, `channels_integration_applebusiness`, `channels_integration_smoochio`, `channels_integration_smoochiowechat`, `channels_integration_livechat`, `channels_integration_incontactoem`, `channels_integration_textel`, `channels_integration_stripepayments`, `channels_integration_guide`, `channels_integration_webanalytics`, `channels_integration_customercard`, `channels_integration_endusermatcher`, `channels_integration_richmessagesettings`, `channels_integration_monitora`, `channels_integration_appointmentscheduling`, and others

### `botBuilder` - Bot builder
- `chatbot` - Chatbot configuration and data
- `marketplace` - Bot marketplace
- `rasa_management_api` - RASA NLU management

## Database Schema Documentation

**IMPORTANT**: Before querying any table, check if schema documentation exists in `docs/database-schema-*.md`.

Available schemas:
- **`be_brands`** → `docs/database-schema-be-brands.md` - Master brand/tenant registry with CXone integration fields

When working with documented tables:
1. **Read the schema doc first** to understand key fields and indexes
2. **Use the provided query patterns** instead of writing from scratch
3. **Follow the filtering rules** (e.g., `be_brands` always needs `active=1 AND deleted=0`)
4. **Avoid obsolete fields** marked in the documentation

Check for new schema docs with:
```bash
ls docs/database-schema-*.md
```

## Query Templates

### Tenant Data Lookup

#### By Brand ID (with tenant correlation)
```json
{
  "query": "SELECT name, acd_cluster, brands_id, tenant_id, business_unit_id FROM be_brands WHERE brands_id = 1037",
  "database": "be_com",
  "host": "platform"
}
```

**Real Example Response**:
```json
[
  {
    "name": "perm_pranav_do32",
    "acd_cluster": "do32",
    "brands_id": 1037,
    "tenant_id": "11e7f0b2-fee6-7310-8068-0242ac110004",
    "business_unit_id": 4453
  }
]
```

#### Batch Lookup - Enrich Multiple Business Units (IN Clause)

**Use Case**: After discovering business units from Kibana logs, enrich all of them with tenant data in a single query.

```bash
curl -k -X POST "https://ao-de-sql-select.digeng.prod.internal:41001/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SELECT name, acd_cluster, brands_id, tenant_id, business_unit_id FROM be_brands WHERE business_unit_id IN (4602639, 4600249, 4601728) ORDER BY business_unit_id", "database": "be_com", "host": "platform"}'
```

**Response**: Array with all matching records
```json
[
  {
    "name": "PROPEL HOLDINGS USA",
    "acd_cluster": null,
    "brands_id": 2006,
    "tenant_id": "11eab65c-0d24-2320-85ce-0242ac110002",
    "business_unit_id": 4600249
  },
  {
    "name": "MAPS CU",
    "acd_cluster": null,
    "brands_id": 2736,
    "tenant_id": "11ebb71e-3552-4ca0-87c1-0242ac110003",
    "business_unit_id": 4601728
  },
  {
    "name": "FAREPORTAL INC",
    "acd_cluster": null,
    "brands_id": 1332,
    "tenant_id": "11ebf0b6-427c-2b40-99d4-0242ac110002",
    "business_unit_id": 4602639
  }
]
```

**Performance**: Single query for multiple IDs is much more efficient than multiple individual queries (1 query vs N queries).

## Best Practices

- **Check schema docs first**: Read `docs/database-schema-*.md` for documented tables before writing queries
- Always use `LIMIT` clause for exploratory queries
- Test queries in DEV/TEST before PROD
- Use specific column names instead of `SELECT *`
- Use `-k` flag for SSL certificate validation bypass
- Parse JSON with `jq`: `curl ... | jq '.[]'`
- **When looking up by tenantId or businessUnitId**: Skip BE and VF environments (legacy Brand Embassy/Vodafone), focus on IC environments (NA1, EU1, AU1, etc.)
- **Batch lookups**: Use `IN (id1, id2, id3)` clause instead of multiple individual queries for better performance
- **Kibana + SQL workflow**: After discovering business unit IDs from Kibana logs, enrich them in a single SQL query using IN clause
- **ORDER BY**: Add `ORDER BY business_unit_id` when using IN clause to get predictable, sorted results

## Troubleshooting

**IMPORTANT**: When any connection issue occurs, **DO NOT** try alternative URLs, hostnames, or ports. The URL from `environments.yml` is correct — the issue is always connectivity. Present the troubleshooting steps below to the user and let them fix the connectivity problem.

### Connection refused / Connection timeout

**Symptoms**: `curl: (7) Failed to connect`, `Connection refused`, or request hangs/times out.

**Root cause**: SSH tunnel is not active or VPN is not connected.

**Diagnosis**:
```bash
# 1. Check if the tunnel port is open locally
lsof -i :<PORT>

# 2. If nothing is shown, the SSH tunnel is not active
```

**Resolution — present these steps to the user**:
1. **Check if SSH tunnel is active** for the target environment (use the `sshTunnel` field from `environments.yml`)
2. **If tunnel is not active**, ask the user to establish it:
   ```
   You need an SSH tunnel to reach <ENVIRONMENT_NAME>.
   Please run the following command (from environments.yml):

   <sshTunnel command from environments.yml>

   Replace <sshUsername> with your username.
   Once the tunnel is established, let me know and I'll retry.
   ```
3. **If tunnel IS active but still failing**, suggest:
   - Check VPN connection (some environments require VPN)
   - Verify the SSH tunnel hasn't dropped: `lsof -i :<PORT>`
   - Re-establish the tunnel if it dropped
   - Check if the user's SSH key is configured for the bastion host

### SSL certificate errors

**Symptoms**: `SSL certificate problem`, `certificate verify failed`

**Resolution**: The `-k` flag should already be in use. Ensure all curl commands include `-k`.

### curl: "blank argument where content is expected"

- Quote the entire URL: `curl -k -X POST "https://.../"` (not `'https://...'`)
- Use single quotes for JSON data: `-d '{...}'`
- Avoid line continuation in `-d` parameter - keep JSON on one line

### Empty response `[]`

Query returned no results. Verify your WHERE clause conditions.

### Error response / "Unknown database" / "Unknown host"

- Verify `database` and `host` parameter values using the GET discovery endpoint
- The `host` parameter must be one of: `platform`, `channels`, `botBuilder`
- Use GET endpoint to list valid database names for each host

### Environment not found in environments.yml

If the user asks to query an environment that doesn't have a `sqlSelect` entry in `environments.yml`:
- Inform the user that SQL Select is not available for that environment
- Do NOT attempt to guess or construct a URL
- Suggest they check with the DevOps team if they need access

## Timestamp Column Types — Critical for Correct Comparisons

**IMPORTANT**: Many `be_com` tables store timestamps as `INT` (Unix timestamp), not `DATETIME`/`TIMESTAMP`.
Comparing an `INT` column to `NOW() - INTERVAL 90 DAY` is **silently wrong**: MySQL casts the DATETIME to a numeric string like `20251212103000`, which is always larger than any Unix timestamp — so the condition matches ALL rows regardless of age.

### Always verify column type before writing time-based WHERE clauses

```bash
curl -k -s -X POST "https://<SQLSELECT_URL>/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SHOW COLUMNS FROM <table> LIKE \"<column>\"", "database": "be_com", "host": "platform"}'
```

### Correct comparison by type

| Column type | Correct expression |
|---|---|
| `int` / `int unsigned` | `col < UNIX_TIMESTAMP(NOW() - INTERVAL N DAY)` |
| `datetime` / `timestamp` | `col < NOW() - INTERVAL N DAY` |

### Known column types in `be_com` (platform-backend cleaners)

| Table | Column | Type | Correct expression |
|---|---|---|---|
| `be_api_access_tokens` | `expires` | `int` | `expires < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_users_tokens` | `expireAt` | `int` | `expireAt < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_auth_tokens` | `expired_at` | `int unsigned` | `expired_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_user_slots` | `routable_since` | `int unsigned` | `routable_since < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_job_transactions` | `last_update_at`, `created_at` | `int` | `last_update_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_batch_action` | `created_at` | `int` | `created_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_custom_field_form_submission` | `created_at` | `int` | `created_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)` |
| `be_emails_queues` | `date_added` | `datetime` | `date_added < NOW() - INTERVAL 90 DAY` |
| `be_export_queues` | `created_at` | `timestamp` | `created_at < NOW() - INTERVAL 90 DAY` |
| `be_logs_security_events` | `datetime` | `timestamp` | `datetime < NOW() - INTERVAL 90 DAY` |
| `be_temporary_reply_attachment` | `created_at` | `timestamp` | `created_at < NOW() - INTERVAL 7 DAY` |

---

## EU1 (BE Legacy Stack) — Different Access Pattern

PROD EU1 uses a legacy BE architecture. The sql-select service is **not accessible via HTTPS tunnel** — the ELB redirects all traffic to the main app regardless of Host header.

**Access method**: SSH remote command execution directly on the EU1 bastion.

```bash
# Note: HTTP (not HTTPS), no port suffix, no --resolve needed
ssh -o StrictHostKeyChecking=no -o BatchMode=yes <user>@54.75.213.230 \
  'curl -s -H "Content-Type: application/json" \
   -d "{\"query\": \"SELECT COUNT(*) AS total FROM be_api_access_tokens\", \"database\": \"be_com\", \"host\": \"platform\"}" \
   http://sql-select.prod.eu-west-1.aws.be.loc/'
```

Key differences from IC environments:

| | IC environments | BE EU1 |
|---|---|---|
| Protocol | HTTPS | HTTP |
| URL | `<prefix>-de-sql-select.digeng.prod.internal:<port>` | `http://sql-select.prod.eu-west-1.aws.be.loc/` |
| Access | Local SSH tunnel + `--resolve` | SSH remote exec on bastion |
| Bastion | varies per region | `54.75.213.230` |
| Adminer | — | `https://adminer-eu1.brandembassy.com/` |

---

## Handling Heavy Queries (502 Timeout)

Correlated subqueries (`NOT EXISTS`, `EXISTS`) on tables with >20–30M rows will return **502 Bad Gateway** — the service times out after ~30s.

**Strategy:**
1. Run full query first
2. On 502 → run simplified version without the expensive subquery
3. Mark result as `(approx)` in notes

**Example** — `be_job_transactions` cleaner query times out on NA1 PROD (105M rows):

```sql
-- Full query (times out on large tables)
SELECT COUNT(*) FROM be_job_transactions t
WHERE t.last_update_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)
  AND t.total_job_count = t.succeeded_job_count
  AND NOT EXISTS (
    SELECT 1 FROM be_workflows w WHERE w.running_transaction_id = t.job_transaction_id
  )

-- Fallback without NOT EXISTS (slightly overestimates — includes active workflow rows)
SELECT COUNT(*) FROM be_job_transactions t
WHERE t.last_update_at < UNIX_TIMESTAMP(NOW() - INTERVAL 90 DAY)
  AND t.total_job_count = t.succeeded_job_count
```

---

## Running Multiple Queries Reliably

**Do not use parallel `&` in bash** — stdout from background processes is interleaved and results cannot be reliably matched to table names.

**Use sequential loop with labels:**

```bash
HOST="ao-de-sql-select.digeng.prod.internal:43005"
RESOLVE="ao-de-sql-select.digeng.prod.internal:43005:127.0.0.1"

for table in be_api_access_tokens be_users_tokens be_job_transactions; do
  result=$(curl -sk -H "Content-Type: application/json" \
    -d "{\"query\": \"SELECT COUNT(*) AS total FROM $table\", \"database\": \"be_com\", \"host\": \"platform\"}" \
    https://$HOST/ --resolve $RESOLVE)
  echo "$table: $result"
done
```

Or write parallel results to named temp files if speed is needed:

```bash
curl -sk ... > /tmp/result_be_api_access_tokens &
curl -sk ... > /tmp/result_be_users_tokens &
wait
echo "be_api_access_tokens: $(cat /tmp/result_be_api_access_tokens)"
echo "be_users_tokens: $(cat /tmp/result_be_users_tokens)"
```

---

## Limitations

- Read-only: `SELECT`, `SHOW TABLES`, and `DESCRIBE` are allowed; write operations are blocked
- Queries timeout after ~30 seconds
- Large result sets may be truncated
- Correlated subqueries (`NOT EXISTS`, `EXISTS`) on tables >20M rows will likely 502 — use fallback strategy above
