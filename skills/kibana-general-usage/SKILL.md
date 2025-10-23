---
name: "Kibana: General Usage"
description: "General usage instructions for Elasticsearch queries via Kibana API endpoint with proper field specification, time ranges, and query patterns"
when_to_use: "When performing any Kibana/Elasticsearch queries, searching application logs, or investigating system behavior"
allowed-tools: "mcp__dev-kibana-mcp-server__execute_kb_api, mcp__dev-kibana-mcp-server__get_status"
---

# KIBANA.md

## TL;DR SUMMARY
**Specialized instructions for Elasticsearch queries via Kibana API endpoint `/internal/search/es`.**

**CRITICAL:** "Kibana search" = POST to `/internal/search/es` with Elasticsearch query body, NOT Kibana UI.

**ALWAYS:** Use "default" namespace only, search application logs (never Kibana objects), specify `_source` fields explicitly.

---

# CRITICAL RULES (MUST FOLLOW)

## RULE 1: API Endpoint
- **Endpoint**: `/internal/search/es`
- **Method**: POST with JSON query in request body
- **Namespace**: Always use "default" namespace only

## RULE 2: Field Specification
- **NEVER send query without `_source` field definition**
- **ALWAYS specify exact fields you want to receive in `_source` array**
- **ONLY include `ctxt_json` when explicitly requested by user**

## RULE 3: Time Ranges
- **Default**: Last 4 hours when no time specified by user
- **Always inform user** you're using 4-hour default
- **Event investigation**: Use -1 hour to +3 hours around event time
- **All timestamps are UTC**

## RULE 4: Use appropriate index patterns depending on your task
If you know you are looking only for logs from a specific service, use the corresponding index pattern to optimize performance and relevance.

- For investigating logs from all services, use `logstash-*`.
- For investigating logs from `platform-backend`, use `logstash-app-*`.
- For investigating logs from lambda functions, use `logstash-lambda-*`.
- For investigating logs from microservices, use `logstash-microservices-*`.
- For investigating logs from channel integrations, use `logstash-channel-*`.
- For investigating logs from chat, use `logstash-chat-*`.

---

# STANDARD QUERY TEMPLATE

**Copy-paste ready template:**

```json
{
  "params": {
    "index": "logstash-*",
    "body": {
      "_source": [
        "@timestamp",
        "message",
        "log_level",
        "ctxt_caller_service_id",
        "environment"
      ],
      "query": {
        "bool": {
          "must": [
            { "match_phrase": { "message": "{{SEARCH_TEXT}}" } }
          ]
        }
      },
      "sort": [{ "@timestamp": { "order": "desc" }}],
      "size": 50
    }
  }
}
```

**Template customization:**
- Replace `{{SEARCH_TEXT}}` with actual search terms
- Modify `_source` array to include only needed fields
- Add time range if needed (see patterns below)
- Adjust `size` (max 1000)

---

# AVAILABLE FIELDS

| Field | Description | Usage |
|-------|-------------|-------|
| `@timestamp` | Log timestamp (UTC) | **Always include** for time analysis |
| `message` | Main log content | **Primary search field** |
| `log_level` | ERROR, WARNING, INFO, DEBUG | Filter by severity |
| `ctxt_caller_service_id` | Source service name | Service-specific searches |
| `ctxt_integration_type` | Integration type | Same domain as caller_service_id |
| `environment` | qa, prod, dev | Environment filtering |
| `ctxt_http_method` | GET, POST, etc. | HTTP request analysis |
| `ctxt_uid` | User identifier | User tracking |
| `ctxt_execution_time` | Operation duration | Performance analysis |
| `ctxt_trace_id` | Distributed trace ID | Cross-service tracing |
| `ctxt_url` | Request URL/path | Endpoint analysis |
| `ctxt_json` | Structured data | **Only when user requests** |

**Field selection rules:**
- Include only fields you need for performance
- Always include `@timestamp` for time-based queries
- Remove `ctxt_json` unless explicitly requested

# QUERY PATTERNS

## Pattern 1: Basic Search
```json
"query": {
  "bool": {
    "must": [
      { "match_phrase": { "message": "{{SEARCH_TEXT}}" } }
    ]
  }
}
```

## Pattern 2: Time Range (Default 4 hours)
```json
"query": {
  "bool": {
    "must": [
      { "match_phrase": { "message": "{{SEARCH_TEXT}}" } },
      {
        "range": {
          "@timestamp": {
            "gte": "{{START_TIME}}",
            "lte": "{{END_TIME}}"
          }
        }
      }
    ]
  }
}
```

## Pattern 3: Error Logs Only
```json
"query": {
  "bool": {
    "must": [
      { "term": { "log_level": "ERROR" } },
      { "term": { "environment": "{{ENV}}" } }
    ]
  }
}
```

## Pattern 4: Trace Following
```json
"query": {
  "bool": {
    "must": [
      { "term": { "ctxt_trace_id": "{{TRACE_ID}}" } }
    ]
  }
},
"sort": [{ "@timestamp": { "order": "asc" }}]
```

**Query type selection:**
- `match_phrase`: Exact phrase matching
- `match`: Flexible text matching
- `term`: Exact keyword matching (better performance)
- `range`: Numerical/date ranges
- `wildcard`: Pattern matching (use sparingly)

# COMMON USE CASES

## 1. Error Investigation
```json
{
  "params": {
    "index": "logstash-*",
    "body": {
      "_source": ["@timestamp", "message", "log_level", "ctxt_caller_service_id", "environment", "ctxt_trace_id"],
      "query": {
        "bool": {
          "must": [
            { "term": { "log_level": "ERROR" } },
            { "term": { "environment": "{{ENV}}" } },
            { "match": { "message": "{{ERROR_KEYWORD}}" } }
          ]
        }
      },
      "sort": [{ "@timestamp": { "order": "desc" }}],
      "size": 100
    }
  }
}
```

## 2. Integration Monitoring
```json
{
  "params": {
    "index": "logstash-*",
    "body": {
      "_source": ["@timestamp", "message", "ctxt_integration_type", "ctxt_http_method", "ctxt_url"],
      "query": {
        "bool": {
          "must": [
            { "term": { "ctxt_integration_type": "{{INTEGRATION}}" } },
            { "term": { "environment": "{{ENV}}" } }
          ]
        }
      },
      "sort": [{ "@timestamp": { "order": "desc" }}],
      "size": 50
    }
  }
}
```

## 3. Trace Following
```json
{
  "params": {
    "index": "logstash-*",
    "body": {
      "_source": ["@timestamp", "message", "ctxt_trace_id", "ctxt_caller_service_id", "ctxt_execution_time"],
      "query": {
        "bool": {
          "must": [
            { "term": { "ctxt_trace_id": "{{TRACE_ID}}" } }
          ]
        }
      },
      "sort": [{ "@timestamp": { "order": "asc" }}],
      "size": 100
    }
  }
}
```

---

# RESPONSE PROCESSING

## Large Response Workflow

**For large Elasticsearch responses, use 2-step approach:**

**Step 1 - Minimize:**
```
Minimize this Elasticsearch response for token efficiency.
Keep only fields relevant to {{TOPIC}}. Truncate long text to key excerpts.
Output compact JSON.
```

**Step 2 - Analyze:**
```
Using the minimized data above, summarize main patterns/issues.
```

**Benefits:**
- Reduced token usage
- Better analysis focus
- Handles large datasets efficiently

---

# EXECUTION CHECKLIST

**Before sending query:**
- [ ] Using `/internal/search/es` endpoint
- [ ] `_source` fields explicitly specified
- [ ] Time range included (default 4 hours if none specified)
- [ ] Query uses appropriate pattern from above
- [ ] Placeholders replaced with actual values

**Query optimization:**
- Start with 50 results, increase if needed
- Use `term` for exact matches (faster than `match`)
- Add time ranges to limit scope
- Remove unnecessary fields from `_source`
