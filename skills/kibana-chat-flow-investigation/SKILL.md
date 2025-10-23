---
name: "Kibana: Chat Flow Investigation"
description: "Investigate chat flow issues across multiple services (chat-window, lambda-chat-gateway, channel-integration-chat, platform-backend) using specialized Elasticsearch queries"
when_to_use: "When debugging chat flow issues, tracing chat requests across services, or analyzing chat system problems"
allowed-tools: "mcp__dev-kibana-mcp-server__execute_kb_api, mcp__dev-kibana-mcp-server__get_status"
---

# Kibana: Chat Flow Investigation

## TL;DR SUMMARY
**Specialized instructions for investigating chat flow issues across multiple services using Kibana Elasticsearch queries.**

**CRITICAL:** Always use instructions in conjunction with general Kibana querying rules in `GENERAL_INSTRUCTIONS_TO_REQUEST_KIBANA.md`.

**CRITICAL:** Chat flows span 4 services: chat-window, lambda-chat-gateway, channel-integration-chat, and platform-backend.

**ALWAYS:** Start with chatWindowId from chat-window logs, then trace through connectionId and ctxt_trace_id across services.

**ALWAYS:** Use only provided query patterns to any queries.

---

# CRITICAL RULES (MUST FOLLOW)

## RULE 1: Service Identification
- **chat-window**: `program = "dfo-chat"` in index `logstash-chat-*`
- **lambda-chat-gateway**: `ctxt_integration_type = "chat-gateway-<lambdaFunction>"`
- **channel-integration-chat**: `ctxt_integration_type = "chat"`
- **platform-backend**: `ctxt_integration_type = "platform"`

## RULE 2: Key Identifiers
- **chatWindowId**: Found in `ctxt_detail` field, persists across connection refreshes
- **connectionId**: Found in `ctxt_json`, changes when patron refreshes window
- **websocketConnectionId**: Alternative connection ID in `ctxt_json` of channel integration
- **ctxt_trace_id**: Links requests across services

## Rule 3: Key terms
- **Chat Window**: Frontend interface where Patron chats
- **Lambda-chat-gateway**: AWS Lambda handling WebSocket messages
- **Channel-integration-chat**: Service processing chat messages
- **Platform-backend**: Core service managing business logic
- **WebSocket**: Real-time connection between Chat Window and Lambda
- **Contact**: Entity created on first message, triggers routing
- **Contact Number**: Unique identifier for Contact
- **RoutingQueue**: Assigned queue for Contact
- **Agent**: Assigned agent for Contact
- **Patron**: End user chatting via Chat Window
- **Push Updates**: Real-time events sent to Chat Window (e.g., CaseCreatedEvent, MessageCreatedEvent)
- **Custom Fields**: Additional data sent by Patron, separate from messages

## RULE 4: Flow Investigation Order
1. **Start with Contact Creation** log in platform-backend to get `ctxt_trace_id`
2. **Get Chat Window ID** with Trace ID
3. **Analyze communication** in lambda-chat-gateway using connectionId
4. If needed, **Analyze full request flow** using ctxt_trace_id across all services

---

# CHAT FLOW SEQUENCE

## Complete Flow (Normal Operation)
1. **Chat window** initializes WebSocket connection with API Gateway → Lambda
2. **Lambda-chat-gateway** handles each WebSocket message from chat window
3. **Channel-integration-chat** processes requests forwarded from lambda
4. **Platform-backend** executes business logic (creates messages, contacts, routing)
5. **Platform-backend** sends push update events to SQS queue
6. **Lambda-chat-gateway** consumes SQS events and forwards to WebSocket
7. **Chat window** receives WebSocket messages with real-time updates

## Key Events to Track
- **Contact creation** (triggered by first message)
- **Contact routing** to appropriate queue and agent
- **Push updates**: `CaseCreatedEvent`, `CaseInboxAssigneeChangedEvent`, `MessageCreatedEvent`
- **Custom field events** sent by patron (separate from messages)

---

# AVAILABLE FIELDS BY SERVICE

## Chat Window (logstash-chat-*)
| Field | Description | Usage |
|-------|-------------|-------|
| `program` | Service identifier | **Must be "dfo-chat"** |
| `ctxt_detail` | JSON containing chatWindowId and other data | **For searching only, not data retrieval** |
| `message` | Log content | Initialization and events |

## Lambda Chat Gateway
| Field | Description | Usage |
|-------|-------------|-------|
| `ctxt_integration_type` | Must start with "chat-gateway-" | Service identification |
| `ctxt_json` | Contains connectionId and other data | **Search within this field** |
| `chatWindowId` | Chat window identifier | Found in ctxt_json, use for cross-reference |
| `connectionId` | WebSocket connection ID | Found in ctxt_json, **changes on refresh** |
| `message` | Log content | WebSocket events and SQS processing |

## Channel Integration & Platform Backend
| Field | Description | Usage |
|-------|-------------|-------|
| `ctxt_integration_type` | "chat" or "platform" | Service identification |
| `ctxt_trace_id` | Distributed trace ID | **Cross-service linking** |
| `websocketConnectionId` | Alternative connection ID | Found in ctxt_json of channel integration |
| `message` | Business logic events | Event analysis |

---

# QUERY PATTERNS

## Pattern 1: Get Trace ID from Contact Creation
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_integration_type", "ctxt_trace_id"],
            "query": {
                "bool": {
                    "must": [
                        { "match_phrase": { "message": "New Contact with number #{{contactNumber}} is going to be created" } },
                        { "term": { "ctxt_integration_type": "platform" } }
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "desc" }}],
            "size": 1
        }
    }
}
```

## Pattern 2: Get Chat Window ID and Connection ID from Trace ID
Chat window ID is in `destination` field inside `ctxt_json`.
Connection ID is also in `ctxt_json` as `connectionId`.
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_integration_type","message", "ctxt_json"],
            "query": {
                "bool": {
                    "must": [
                        { "match_phrase": { "message": "Handling chat window event." } },
                        { "match_phrase": { "ctxt_trace_id": "{{traceId}}" } },
                        { "match_phrase": { "ctxt_json": "\"destination\":{" } }
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "asc" }}],
            "size": 1
        }
    }
}
```

## Pattern 3: Analyze communication in lambda-chat-gateway by given connectionId
Use this to see all messages for a specific connectionId, ignoring pings/pongs.
```json
{
    "params": {
        "index": "logstash-lambda-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_integration_type","message", "ctxt_json"],
            "query": {
                "bool": {
                    "must": [
                        { "match_phrase": { "ctxt_json": "{{connectionId}}" } }
                    ],
                    "must_not": [
                        { "match_phrase": { "ctxt_json": "ping" } },
                        { "match_phrase": { "ctxt_json": "pong" } },
                        { "match_phrase": { "message": "HTTP request to" } },
                        { "match_phrase": { "message": "finished successfully" } },
                        { "match_phrase": { "message": "finish successfully" } },
                        { "match_phrase": { "message": "SenderTypingStarted" } },
                        { "match_phrase": { "message": "SenderTypingEnded" } },
                        { "match_phrase": { "message": "sent" } },
                        { "match_phrase": { "message": "finished" } },
                        { "match_phrase": { "message": "Handling chat window event." } }
                    ]
                }
            },
            "sort": [{ "@timestamp": { "order": "asc" }}],
            "size": 100
        }
    }
}
```

## Pattern 4: Analyze specific request by Trace ID across all services
```json
{
    "params": {
        "index": "logstash-*",
        "body": {
            "_source": ["@timestamp", "message", "ctxt_integration_type", "ctxt_caller_service_id", "ctxt_execution_time"],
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

---


# INVESTIGATION WORKFLOW

## Step 1: Find Contact Creation Log
1. Search for message containing: `"New Contact with number #<contactNumber> is going to be created"`
   - Use Pattern 1 to search
   - Replace `{{contactNumber}}` with the actual contact number
   - Look in `ctxt_integration_type: "platform"` logs
   - Extract the `ctxt_trace_id` from this log entry

## Step 2: Find Chat Window Event Handler
1. Using the `ctxt_trace_id` from Step 1, search for:
   - Use Pattern 2 to search
   - Message containing: `"Handling chat window event."`
   - This should be the first occurrence in the trace

## Step 3: Extract Chat Window ID and Connection ID
1. From the log entry found in Step 2:
   - Look at the `ctxt_json` field
   - Extract `destination` value - this is your `chatWindowId`
   - Extract `connectionId` value

## Step 4: Analyze communication in lambda-chat-gateway
1. Using the `connectionId` from Step 3, search for:
    - Use Pattern 3 to search
    - This will show all messages for that connection
2. Review the sequence of messages and events
3. Identify any anomalies or errors in the flow
4. Note timestamps of key events
5. If needed, extract `ctxt_trace_id` from any message for further tracing

## Step 5: Trace Full Request Flow
1. Using any `ctxt_trace_id` obtained, search across all services:
   - Use Pattern 4 to search
2. Review the sequence of events across services
3. Identify where the flow may have broken down or errors occurred
4. Note any error messages or unexpected behavior
5. Verify that each service processed the request successfully
6. Check for push update generation and delivery
7. Confirm entity creation and assignments (Contact, RoutingQueue, Agent)

---

# TROUBLESHOOTING CHECKLIST

**Before investigating:**
- [ ] Have Contact Number from user or support ticket
- [ ] Know approximate timeframe of issue
- [ ] Understand expected vs actual behavior

**During investigation:**
- [ ] Verified chat window initialization
- [ ] Traced request through all 4 services
- [ ] Checked for error logs in each service
- [ ] Verified push update generation and delivery

**Entity checks:**
- [ ] Contact created successfully
- [ ] Routing queue assignment occurred
- [ ] Agent assignment completed
- [ ] Custom fields processed correctly if they were sent

# RED FLAGS
- Contact was not created
- Contact was created but not routed to routing queue
- Contact was routed but no agent was assigned
- Push updates were not sent to chat window
- Errors in any service logs during the flow

If any red flags are found, provide detailed findings.
