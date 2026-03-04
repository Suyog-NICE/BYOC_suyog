---
name: "Kibana: Cross-Service Request Tracing"
description: "Trace requests across DFO components using ctxt_trace_id, ctxt_caller_service_id, and other tracing headers logged by all services"
when_to_use: "When tracing a request across multiple DFO services, debugging cross-service issues, or investigating request flow through the system"
allowed-tools: "mcp__ic-*-kibana__*"
---

# Kibana: Cross-Service Request Tracing

## TL;DR SUMMARY
**Trace requests across DFO components using distributed tracing fields (ctxt_trace_id, ctxt_caller_service_id, etc.).**

**CRITICAL:** Always use in conjunction with general Kibana querying rules in `kibana-general-usage` skill.

**ALWAYS:** Start with the known identifier (trace ID, brand ID, error message) and expand outward across services.

**ALWAYS:** Use only provided query patterns for queries.

---

# DFO TRACING ARCHITECTURE

## How Tracing Works

Every DFO component propagates HTTP headers when calling other components. These headers are logged as context fields, enabling cross-service request tracing.

### HTTP Headers (propagated between services)

| Header (* = mandatory) | Description | Log Field |
|---|---|---|
| **X-Trace-ID*** | UUID identifying the full request chain | `ctxt_trace_id` |
| **X-Caller-Service-ID*** | Service making the call | `ctxt_caller_service_id` |
| **User-Agent*** | Client identifier | Varies by service |
| X-Aws-Request-ID | AWS context request ID | `ctxt_aws_request_id` |
| X-Amzn-Trace-ID | AWS ALB trace ID | `ctxt_amzn_trace_id` |
| Originating-Service-Identifier | First service in the chain | `ctxt_originating_service_identifier` |
| Immediate-Service-Identifier | Last service before current | `ctxt_immediate_service_identifier` |

### Key Log Fields (by component type)

**Backend components** log:
- `ctxt_trace_id` - UUID linking all logs for one request chain (mandatory)
- `ctxt_integration_type` - Component identifier (e.g., "platform", "chat", "whats-app")
- `ctxt_caller_service_id` - Who called this component (can be empty for internally-originated requests)
- `ctxt_brand_id` - DFO Brand ID (if available)
- `ctxt_user_id` - DFO User ID (if available)
- `ctxt_application_version` - Deployed version tag
- `ctxt_execution_time` - Request processing time in ms

**Lambdas** log:
- `lambda_function` - Lambda identifier (e.g., "event-hub-stream-consume")
- `lambda_version` - Deployed version
- `lambda_request_id` - AWS request ID

### Index Patterns by Service Type

Actual index names follow the pattern `logstash-<type>-ecs-<date>` (e.g., `logstash-app-ecs-2026.03.04`).
Wildcard patterns below match all dates.

| Service Type | Index Pattern | Example ctxt_integration_type |
|---|---|---|
| Platform backend | `logstash-app-*` | `platform` |
| Channel integrations | `logstash-channel-*` | `chat`, `whats-app`, `linked-in`, `incontact-oem` |
| Lambdas | `logstash-lambda-*` | `chat-gateway-*`, `event-hub-*` |
| Microservices | `logstash-microservices-*` | Various |
| Access logs | `logstash-access-*` | N/A (raw nginx logs) |
| All services | `logstash-*` | Use for cross-service searches |

### Understanding the Caller Chain

`ctxt_caller_service_id` identifies the **immediate upstream** caller, not the request origin. It changes at each hop:

Example chat flow: `lambda (no caller)` → channel-integration (`caller: lambda-chat-gateway-chat-window-event`) → platform (`caller: chat`)

To find the **original** caller, check `originating_service_identifier` in access logs (Pattern 5).

---

# QUERY PATTERNS

## Pattern 1: Follow a Trace ID Across All Services
**Use when:** You have a trace ID and need to see the full request flow.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_integration_type", "ctxt_caller_service_id", "ctxt_execution_time", "ctxt_brand_id"],
            "query": {
                "bool": {
                    "must": [
                        { "term": { "ctxt_trace_id": "{{traceId}}" } }
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "asc" }}],
            "size": 100
        }
    }
}
```

## Pattern 2: Find Trace IDs by Caller Service
**Use when:** You need to find requests from a specific caller to investigate.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_trace_id", "ctxt_integration_type", "ctxt_caller_service_id", "ctxt_execution_time"],
            "query": {
                "bool": {
                    "must": [
                        { "term": { "ctxt_caller_service_id": "{{callerServiceId}}" } },
                        { "range": { "@timestamp": { "gte": "now-{{timeRange}}", "lte": "now" }}}
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "desc" }}],
            "size": 10
        }
    }
}
```

## Pattern 3: Find Slow Cross-Service Requests
**Use when:** Investigating performance issues across service boundaries.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_trace_id", "ctxt_integration_type", "ctxt_caller_service_id", "ctxt_execution_time"],
            "query": {
                "bool": {
                    "must": [
                        { "term": { "ctxt_integration_type": "{{integrationTypeValue}}" } },
                        { "range": { "ctxt_execution_time": { "gte": {{minExecutionTimeMs}} }}},
                        { "range": { "@timestamp": { "gte": "now-{{timeRange}}", "lte": "now" }}}
                    ]
                }
            },
            "sort": [{ "ctxt_execution_time": { "order": "desc" }}],
            "size": 10
        }
    }
}
```

## Pattern 4: Find Errors for a Brand Across Services
**Use when:** A brand reports issues and you need to find errors across all services.

**NOTE:** `ctxt_brand_id` is stored as integer in lambda logs but string in channel logs. Use `match` instead of `term` for reliable cross-index queries.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_trace_id", "ctxt_integration_type", "ctxt_caller_service_id", "log_level"],
            "query": {
                "bool": {
                    "must": [
                        { "match": { "ctxt_brand_id": "{{brandId}}" } },
                        { "term": { "log_level": "error" } },
                        { "range": { "@timestamp": { "gte": "now-{{timeRange}}", "lte": "now" }}}
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "desc" }}],
            "size": 20
        }
    }
}
```

## Pattern 5: Trace a Request Through Access Logs
**Use when:** You need raw HTTP details (status code, response time, URL) or the full caller chain.

Access logs contain both `trace_id:"<uuid>"` (DFO) and `amzn_trace_id:"Root=..."` (AWS ALB) in the message.
They also contain `originating_service_identifier` and `immediate_service_identifier` which reveal the full call chain.
```json
{
    "params": {
        "index": "logstash-access-*",
        "body": {
            "_source": ["@timestamp", "message"],
            "query": {
                "bool": {
                    "must": [
                        { "match_phrase": { "message": "trace_id:\"{{traceId}}\"" } }
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "asc" }}],
            "size": 10
        }
    }
}
```

## Pattern 6: Find Trace ID from a Known Message or Error
**Use when:** You have an error message snippet and need to find the trace ID.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_trace_id", "ctxt_integration_type", "ctxt_caller_service_id"],
            "query": {
                "bool": {
                    "must": [
                        { "match_phrase": { "message": "{{errorMessageSnippet}}" } },
                        { "range": { "@timestamp": { "gte": "now-{{timeRange}}", "lte": "now" }}}
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "desc" }}],
            "size": 5
        }
    }
}
```

---

# INVESTIGATION WORKFLOW

## Step 1: Obtain a Trace ID

Start from whichever identifier you have:
- **Have a trace ID**: Skip to Step 2
- **Have a brand ID**: Use Pattern 4 to find errors, extract `ctxt_trace_id`
- **Have an error message**: Use Pattern 6 to find the trace ID
- **Have a caller service**: Use Pattern 2 to find recent requests

## Step 2: Follow the Full Trace

Use Pattern 1 with the trace ID. Sort by `@timestamp: asc` to see the chronological flow.

**Read the results looking for:**
- Which services processed the request (different `ctxt_integration_type` values)
- Who called whom (`ctxt_caller_service_id`)
- Where time was spent (`ctxt_execution_time`)
- Where errors occurred (error messages, non-200 responses)

**Watch out for SQS worker traces** - long-running workers (e.g., slot assignment jobs) reuse the same trace ID across repeated executions over minutes. If you see 100+ hits all in `ctxt_integration_type: "platform"` with repeated "Job execution start/success" messages, you've hit a worker loop, not a cross-service flow. Narrow with a time range or look for a different trace ID.

## Step 3: Check Access Logs (if needed)

Use Pattern 5 to get raw HTTP details: URL, status code, response time.
Access logs also reveal the full caller chain via `originating_service_identifier` and `immediate_service_identifier` embedded in the message text.

## Step 4: Investigate Specific Services

If the trace shows an issue in a specific service, narrow your search:
- Use a service-specific index pattern (e.g., `logstash-channel-*` for channel integrations)
- Add more `_source` fields relevant to that service (e.g., `ctxt_json`, `ctxt_url`)
- Use `kibana-chat-flow-investigation` skill if the issue is in the chat flow

---

# COMMON CALLER SERVICE IDS

| ctxt_caller_service_id | Service |
|---|---|
| `dfo-platform` | Platform backend (self-calls) |
| `chat` | Chat channel integration |
| `lambda-chat-gateway-chat-window-event` | Lambda chat gateway |
| `incontact-oem` | CXone OEM integration |
| `agent-console` | Agent console frontend |
| `telegram` | Telegram integration |
| `mock` | Mock/test integration |
| (empty string) | Internally-originated request |

---

# TROUBLESHOOTING

**No results for a trace ID:**
- Expand the time range (traces may span longer than expected)
- Search in `logstash-*` (broadest index) to ensure you're not missing a service
- The trace ID may have been regenerated mid-chain if a component didn't propagate it

**Trace stops at one service:**
- The receiving service may not have logged the incoming trace ID
- Check access logs (Pattern 5) to confirm the request reached the next service
- Look for error responses that may have terminated the chain

**Access logs show trace_id as "-":**
- The calling service did not send the X-Trace-ID header
- This typically happens with external/browser requests that initiate the chain
- The first DFO component should generate a new trace ID in this case

**Multiple traces for one logical flow:**
- Some flows trigger async processing (SQS, Kinesis) which starts new trace chains
- Look for messages like "pushed into queue" or "Event will be pushed to" to find where the chain splits
- Search for the async job ID in subsequent traces
