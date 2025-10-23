---
name: "Kibana: Efficiently Discover Unique Errors"
description: "Systematically discover all unique error types in Kibana logs using iterative exclusion search while optimizing token usage"
when_to_use: "When you need to find comprehensive error patterns, investigate error landscapes, or discover less frequent error types"
allowed-tools: "mcp__dev-kibana-mcp-server__execute_kb_api, mcp__dev-kibana-mcp-server__get_status"
---

# Unique Error Search Protocol for Kibana MCP

Take into account [SKILL.md](../kibana-general-usage/SKILL.md) but instructions in this file have greater weight for this specific task.

## Overview

This protocol describes how to systematically discover all unique error types in Kibana logs while being conscious of token usage. The approach uses iterative exclusion to find comprehensive error patterns without overwhelming API responses.

## Core Strategy

The strategy is to search for errors, identify the most common ones, then exclude them from subsequent searches to discover less frequent error patterns. This continues until no more errors are found.

## Step-by-Step Process

### 1. Initial Error Search

Choose appropriate index pattern based on your investigation scope, you can read about them in [SKILL.md](../kibana-general-usage/SKILL.md).

Start with a broad search for errors and exceptions in your target time window:

```bash
mcp__dev-kibana-mcp-server__execute_kb_api
  method: "POST"
  path: "/api/console/proxy"
  params: {"path": "<logstash pattern>/_search", "method": "POST"}
  body: {
    "query": {
      "bool": {
        "must": [
          {"range": {"@timestamp": {"gte": "now-1h"}}},
          {"term": {"log_level": ["ERROR", "CRITICAL"]}}
        ]
      }
    },
    "sort": [{"@timestamp": {"order": "desc"}}],
    "size": 3,
    "_source": ["message", "@timestamp"]
  }
```

**Key Parameters:**
- `size: 3` - Limits results to save tokens while getting representative samples
- `_source: ["message", "@timestamp"]` - Only fetch necessary fields
- Time range (`now-1h`) - Adjust based on investigation needs

### 2. Analyze and Document Results

For each batch of results:
1. **Document the error patterns** - Note the error types and their characteristics
2. **Count total hits** - The `total.value` field shows how many similar errors exist
3. **Identify exclusion criteria** - Determine unique text patterns to exclude

### 3. Iterative Exclusion Search

For each subsequent search, exclude previously found error patterns:

```bash
mcp__dev-kibana-mcp-server__execute_kb_api
  method: "POST"
  path: "/api/console/proxy"
  params: {"path": "logstash-app-*/_search", "method": "POST"}
  body: {
    "query": {
      "bool": {
        "must": [
          {"range": {"@timestamp": {"gte": "now-1h"}}},
          {"term": {"log_level": ["ERROR", "CRITICAL"]}}
        ],
        "must_not": [
          {"query_string": {"query": "newrelic.enabled", "fields": ["message"]}},
          {"query_string": {"query": "firstLevelMessageId is not expected to be null", "fields": ["message"]}},
          {"query_string": {"query": "NotFoundException with message User", "fields": ["message"]}}
        ]
      }
    },
    "sort": [{"@timestamp": {"order": "desc"}}],
    "size": 3,
    "_source": ["message", "@timestamp"]
  }
```

### 4. Continue Until Complete

Repeat step 3, adding new exclusion criteria each time, until:
- `hits.total.value` becomes 0, OR
- No new error patterns are discovered

## Token Optimization Best Practices

### Efficient Field Selection
- Always use `_source` to limit returned fields
- Only fetch `["message", "@timestamp"]` for error analysis
- Avoid fetching full log objects which can be very large

### Smart Query Limits
- Use `size: 3` for discovery - gives enough samples without excess
- Increase only if you need more examples of a specific error pattern
- Never use large `size` values (>10) for exploratory searches

### Targeted Exclusions
- Use specific text patterns in `must_not` clauses
- Choose unique identifying phrases from error messages
- Avoid overly broad exclusions that might hide related errors

### Time Window Management
- Start with reasonable time windows (`now-1h`, `now-4h`)
- Expand only if insufficient error diversity is found
- Consider peak vs. off-peak times for different error patterns

## Example Workflow

```bash
# Round 1: Find top 3 error types
Search: "Exception OR ERROR" (last 1 hour)
Results:
- NewRelic configuration errors (7,539 hits)
- firstLevelMessageId null errors (1,200 hits)
- API 404 User not found (300 hits)

# Round 2: Exclude Round 1 errors
Exclude: "newrelic.enabled"
Results:
- LogicException firstLevelMessageId (500 hits)
- API NotFoundException User (400 hits)
- Database connection timeout (50 hits)

# Round 3: Exclude Round 1 + Round 2 errors
Exclude: "newrelic.enabled", "firstLevelMessageId"
Results:
- Database timeout errors (45 hits)
- Invalid JWT token (25 hits)
- Memory limit exceeded (10 hits)

# Round 4: Continue excluding...
# ... until hits.total.value = 0
```

## Output Documentation

For each round, document:

```markdown
## Error Analysis Results - [Timestamp]

### Round 1 - Initial Search
- **Total Errors Found**: 10,000+ (in past 1 hour)
- **Top Error Types**:
  1. NewRelic FastCGI configuration (7,539 occurrences)
  2. Logic Exception - firstLevelMessageId null (1,200 occurrences)
  3. API 404 - User not found (300 occurrences)

### Round 2 - Excluding NewRelic Errors
- **Remaining Errors**: 2,461
- **New Error Types**:
  1. [Continue pattern...]
```

## Common Pitfalls to Avoid

1. **Over-broad exclusions** - Don't exclude "ERROR" or "Exception" entirely
2. **Under-specific exclusions** - Don't exclude single words that appear in multiple error types
3. **Ignoring timestamps** - Error patterns may be time-sensitive
4. **Token waste** - Don't fetch unnecessary fields or use large result sets for discovery
5. **Missing context** - Always include timestamp to understand error frequency over time

## Integration with Other Protocols

This protocol can be combined with:
- **Error Investigation Protocol** - Once unique errors are identified, drill down into specific types
- **Performance Monitoring Protocol** - Correlate error spikes with performance metrics
- **Incident Response Protocol** - Use for rapid error landscape assessment during incidents

## Success Criteria

You have successfully completed the unique error search when:
- [ ] All major error patterns have been identified and documented
- [ ] Search results return 0 hits (no more unique errors in time window)
- [ ] Each error type is documented with occurrence count and sample message
- [ ] Token usage remained efficient (small result sets, targeted fields)
- [ ] Time window was appropriate for the investigation scope
