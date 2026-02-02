---
name: "Kibana: Traffic Aggregation by Integration Type"
description: "Aggregate traffic by ctxt_business_unit_id for a specific integration type with pagination support for large datasets"
when_to_use: "When analyzing traffic patterns, investigating business unit usage, or identifying high-traffic units for a specific integration"
allowed-tools: "mcp__ic-*-kibana__*"
---

# Kibana: Traffic Aggregation by Integration Type

## TL;DR

**Two approaches available**:

1. **Composite Aggregations** (Templates 1-4): Efficiently aggregate millions of log records by `ctxt_business_unit_id`. Best for high cardinality (1000s of units) and short time ranges (1-4 hours). Supports pagination and sub-aggregations.

2. **Iterative Discovery** (Advanced Pattern 4): Discover business units one-by-one, counting inbound/outbound messages separately. Best for small cardinality (< 100 units) and long time ranges (7-14+ days) where aggregations may timeout.

**Key optimization**: Always set `"size": 0` in the main query body to skip document retrieval and only return aggregation results.

---

## CRITICAL RULES

**RULE 1: Choose the right approach based on cardinality and time range**
- **Composite aggregations** (Templates 1-4): Best for high cardinality (1000s of units) and short time ranges (< 4 hours)
- **Iterative discovery** (Advanced Pattern 4): Best for small cardinality (< 100 units) and long time ranges (7-14+ days)
- See "Decision Matrix" in Advanced Pattern 4 for detailed comparison

**RULE 2: Always filter by ctxt_integration_type and time range**
- Filter BEFORE aggregating to reduce dataset size
- Default time range: last 4 hours (`"gte": "now-4h", "lte": "now"`)
- Integration type filter is required: `{ "term": { "ctxt_integration_type": "{{INTEGRATION_TYPE}}" } }`

**RULE 3: Field suffix depends on approach**
- **Composite aggregations**: Use `ctxt_business_unit_id.keyword` for aggregation sources
- **Iterative discovery**: Use `ctxt_business_unit_id` (no suffix) for term filters (field is numeric)
- The `.keyword` suffix is ONLY for composite aggregation sources, not for term filters

**RULE 4: Select appropriate index pattern per integration type**
- Channel integrations (email, chat, whatsapp, etc.): `logstash-channel-*`
- Application logs: `logstash-app-*`
- Generic/unknown: `logstash-*`

**RULE 5: Use pagination via after_key for large result sets**
- Composite aggregations return an `after_key` in the response
- Include this `after_key` in subsequent requests to get the next page
- Continue pagination until `after_key` is not present in response

---

## Query Template 1: Basic Traffic Aggregation

**Purpose**: Get traffic counts for top business units without pagination.

**When to use**: Initial analysis, datasets with < 10,000 unique business units.

```json
{
  "params": {
    "index": "logstash-channel-*",
    "body": {
      "size": 0,
      "query": {
        "bool": {
          "must": [
            {
              "term": {
                "ctxt_integration_type": "{{INTEGRATION_TYPE}}"
              }
            },
            {
              "range": {
                "@timestamp": {
                  "gte": "now-4h",
                  "lte": "now"
                }
              }
            }
          ]
        }
      },
      "aggs": {
        "business_units": {
          "composite": {
            "size": 100,
            "sources": [
              {
                "business_unit_id": {
                  "terms": {
                    "field": "ctxt_business_unit_id.keyword",
                    "missing_bucket": true
                  }
                }
              }
            ]
          }
        }
      }
    }
  }
}
```

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type value (e.g., "email", "chat", "whatsapp")

**Response structure**:
```json
{
  "aggregations": {
    "business_units": {
      "after_key": {
        "business_unit_id": "12345"
      },
      "buckets": [
        {
          "key": { "business_unit_id": "10001" },
          "doc_count": 45230
        },
        {
          "key": { "business_unit_id": "10002" },
          "doc_count": 38120
        }
      ]
    }
  }
}
```

---

## Query Template 2: Paginated Aggregation with after_key

**Purpose**: Retrieve all business units across multiple pages for large datasets.

**When to use**: Datasets with > 10,000 unique business units, complete traffic analysis.

**First request** (same as Template 1):
```json
{
  "params": {
    "index": "logstash-channel-*",
    "body": {
      "size": 0,
      "query": {
        "bool": {
          "must": [
            {
              "term": {
                "ctxt_integration_type": "{{INTEGRATION_TYPE}}"
              }
            },
            {
              "range": {
                "@timestamp": {
                  "gte": "now-24h",
                  "lte": "now"
                }
              }
            }
          ]
        }
      },
      "aggs": {
        "business_units": {
          "composite": {
            "size": 100,
            "sources": [
              {
                "business_unit_id": {
                  "terms": {
                    "field": "ctxt_business_unit_id.keyword",
                    "missing_bucket": true
                  }
                }
              }
            ]
          }
        }
      }
    }
  }
}
```

**Subsequent requests** (with after_key from previous response):
```json
{
  "params": {
    "index": "logstash-channel-*",
    "body": {
      "size": 0,
      "query": {
        "bool": {
          "must": [
            {
              "term": {
                "ctxt_integration_type": "{{INTEGRATION_TYPE}}"
              }
            },
            {
              "range": {
                "@timestamp": {
                  "gte": "now-24h",
                  "lte": "now"
                }
              }
            }
          ]
        }
      },
      "aggs": {
        "business_units": {
          "composite": {
            "size": 100,
            "after": {{AFTER_KEY}},
            "sources": [
              {
                "business_unit_id": {
                  "terms": {
                    "field": "ctxt_business_unit_id.keyword",
                    "missing_bucket": true
                  }
                }
              }
            ]
          }
        }
      }
    }
  }
}
```

**Pagination workflow**:
1. Send first request (without `after` parameter)
2. Extract `aggregations.business_units.after_key` from response
3. Send next request with `"after": { "business_unit_id": "value_from_after_key" }`
4. Repeat steps 2-3 until response does not contain `after_key` (last page)

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type value
- `{{AFTER_KEY}}`: JSON object from previous response's `after_key` field
  - Example: `{ "business_unit_id": "12345" }`

---

## Query Template 3: Traffic with Error Rate Sub-Aggregation

**Purpose**: Calculate error rates and performance metrics per business unit.

**When to use**: Investigating quality issues, comparing business unit health.

```json
{
  "params": {
    "index": "logstash-channel-*",
    "body": {
      "size": 0,
      "query": {
        "bool": {
          "must": [
            {
              "term": {
                "ctxt_integration_type": "{{INTEGRATION_TYPE}}"
              }
            },
            {
              "range": {
                "@timestamp": {
                  "gte": "now-4h",
                  "lte": "now"
                }
              }
            }
          ]
        }
      },
      "aggs": {
        "business_units": {
          "composite": {
            "size": 100,
            "sources": [
              {
                "business_unit_id": {
                  "terms": {
                    "field": "ctxt_business_unit_id.keyword",
                    "missing_bucket": true
                  }
                }
              }
            ]
          },
          "aggs": {
            "error_count": {
              "filter": {
                "term": {
                  "log_level": "error"
                }
              }
            },
            "error_rate": {
              "bucket_script": {
                "buckets_path": {
                  "errors": "error_count>_count",
                  "total": "_count"
                },
                "script": "params.errors / params.total * 100"
              }
            },
            "avg_execution_time": {
              "avg": {
                "field": "ctxt_execution_time"
              }
            }
          }
        }
      }
    }
  }
}
```

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type value

**Response structure**:
```json
{
  "aggregations": {
    "business_units": {
      "buckets": [
        {
          "key": { "business_unit_id": "10001" },
          "doc_count": 45230,
          "error_count": {
            "doc_count": 1250
          },
          "error_rate": {
            "value": 2.76
          },
          "avg_execution_time": {
            "value": 342.5
          }
        }
      ]
    }
  }
}
```

**Performance note**: Sub-aggregations add 20-40% overhead. Use only when needed.

---

## Query Template 4: High-Traffic Units Filter (min_doc_count)

**Purpose**: Focus on business units with significant traffic only.

**When to use**: Filtering out low-traffic units, focusing on top contributors.

```json
{
  "params": {
    "index": "logstash-channel-*",
    "body": {
      "size": 0,
      "query": {
        "bool": {
          "must": [
            {
              "term": {
                "ctxt_integration_type": "{{INTEGRATION_TYPE}}"
              }
            },
            {
              "range": {
                "@timestamp": {
                  "gte": "now-4h",
                  "lte": "now"
                }
              }
            }
          ]
        }
      },
      "aggs": {
        "business_units": {
          "composite": {
            "size": 100,
            "sources": [
              {
                "business_unit_id": {
                  "terms": {
                    "field": "ctxt_business_unit_id.keyword",
                    "missing_bucket": false
                  }
                }
              }
            ]
          },
          "aggs": {
            "high_traffic_filter": {
              "bucket_selector": {
                "buckets_path": {
                  "count": "_count"
                },
                "script": "params.count >= {{MIN_DOC_COUNT}}"
              }
            }
          }
        }
      }
    }
  }
}
```

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type value
- `{{MIN_DOC_COUNT}}`: Minimum log count threshold (e.g., 100, 1000, 10000)

**Note**: Set `"missing_bucket": false` to exclude units with null/missing IDs.

---

## Available Fields Reference

| Field | Type | Usage | Example Values |
|-------|------|-------|----------------|
| `ctxt_business_unit_id.keyword` | keyword | Primary aggregation field | "10001", "20045", "99999" |
| `ctxt_integration_type` | keyword | Required filter | "email", "chat", "whatsapp", "voice" |
| `@timestamp` | date | Time range filter | ISO 8601 format |
| `log_level` | keyword | Error rate calculation | "info", "warning", "error", "critical" |
| `ctxt_execution_time` | numeric | Performance metrics | 123.45 (milliseconds) |
| `ctxt_environment` | keyword | Optional environment filter | "prod", "qa", "dev" |
| `ctxt_channel_id` | keyword | Channel-specific analysis | Channel identifier |
| `ctxt_agent_id` | keyword | Agent-specific analysis | Agent identifier |

**Important**: Always use `.keyword` suffix for aggregation fields that are text type.

---

## Common Use Cases

### Use Case 1: Top 100 Business Units by Traffic

**Scenario**: "Show me the top business units by traffic for chat integration in the last 4 hours"

**Query**: Use Template 1 with:
- `integration_type`: "chat"
- `time_range`: "now-4h" to "now"
- `size`: 100

**Expected result**: List of up to 100 business units sorted by doc_count (descending by default).

---

### Use Case 2: Business Units with High Error Rates

**Scenario**: "Which email business units have error rates above 5%?"

**Query**: Use Template 3 with:
- `integration_type`: "email"
- Include error_rate sub-aggregation
- Post-process results to filter error_rate > 5

**Expected result**: Business units with their total traffic, error count, and error rate percentage.

**Note**: Elasticsearch bucket_selector can filter during query, but post-processing is simpler for this use case.

---

### Use Case 3: Performance Analysis by Business Unit

**Scenario**: "What are the average execution times for whatsapp business units?"

**Query**: Use Template 3 with:
- `integration_type`: "whatsapp"
- Include avg_execution_time sub-aggregation
- Optionally filter by min_doc_count (e.g., 100) for statistical significance

**Expected result**: Business units with average execution times, useful for identifying slow units.

---

## Execution Checklist

Before executing a query, verify:

- [ ] **Integration type confirmed**: Know the exact value (case-sensitive)
- [ ] **Index pattern selected**: Use `logstash-channel-*` for most integrations
- [ ] **Set "size": 0** in main query body (critical for performance)
- [ ] **Using .keyword suffix**: `ctxt_business_unit_id.keyword` for aggregation
- [ ] **Time range included**: Default to last 4 hours, adjust as needed
- [ ] **Pagination strategy**: Plan for multiple requests if expecting > 100 units
- [ ] **Sub-aggregations justified**: Only add if metrics are needed (adds overhead)
- [ ] **Environment specified** (if needed): Filter by ctxt_environment if analyzing specific env

---

## Troubleshooting

### Problem: No results returned

**Possible causes**:
1. Integration type value is incorrect or case-sensitive mismatch
2. Time range too narrow (no logs in that period)
3. Index pattern doesn't match integration type
4. Business unit field is empty for all matching logs

**Solutions**:
- Verify integration type with a simple query first: `{ "term": { "ctxt_integration_type": "{{TYPE}}" } }`
- Expand time range to "now-24h" or "now-7d"
- Try `logstash-*` index pattern for broader coverage
- Set `"missing_bucket": true` to see logs without business unit ID

---

### Problem: Query timeout or slow performance

**Possible causes**:
1. Time range too large (processing millions of documents)
2. Too many sub-aggregations
3. Index pattern too broad

**Solutions**:
- Reduce time range to 1-4 hours
- Remove sub-aggregations temporarily (use Template 1)
- Add environment filter: `{ "term": { "ctxt_environment": "prod" } }`
- Reduce page size from 100 to 50

---

### Problem: Missing business_unit_id values in results

**Cause**: Some logs don't have `ctxt_business_unit_id` field populated.

**Solution**: Set `"missing_bucket": true` in the composite aggregation to include a bucket for missing values:
```json
"sources": [
  {
    "business_unit_id": {
      "terms": {
        "field": "ctxt_business_unit_id.keyword",
        "missing_bucket": true
      }
    }
  }
]
```

The missing bucket will have `key: { "business_unit_id": null }`.

---

### Problem: Error rate calculation returns NaN or null

**Cause**:
1. No error logs in the time range (error_count = 0)
2. bucket_script division by zero

**Solution**: Add a null check in the bucket_script:
```json
"script": "params.total > 0 ? (params.errors / params.total * 100) : 0"
```

---

## Advanced Patterns

### Pattern 1: Multi-Level Aggregation (Business Unit + Channel)

Aggregate by both business unit and channel simultaneously:

```json
"sources": [
  {
    "business_unit_id": {
      "terms": {
        "field": "ctxt_business_unit_id.keyword"
      }
    }
  },
  {
    "channel_id": {
      "terms": {
        "field": "ctxt_channel_id.keyword"
      }
    }
  }
]
```

**Result**: Each bucket has both `business_unit_id` and `channel_id` in the key.

---

### Pattern 2: Time Series Aggregation (Traffic Over Time)

Add date_histogram sub-aggregation to see traffic trends:

```json
"aggs": {
  "business_units": {
    "composite": { ... },
    "aggs": {
      "traffic_over_time": {
        "date_histogram": {
          "field": "@timestamp",
          "fixed_interval": "1h"
        }
      }
    }
  }
}
```

**Result**: Each business unit bucket contains hourly traffic distribution.

---

### Pattern 3: Top N Business Units (Without Pagination)

To get exactly top N business units by traffic, use a two-step approach:

**Step 1**: Use composite aggregation to get all business units with traffic counts
**Step 2**: Sort results by doc_count and take top N in post-processing

**Why not use terms aggregation with "size": N?**
- Terms aggregation with size parameter only guarantees approximate top N
- For exact results with large datasets, composite + post-processing is more reliable

---

### Pattern 4: Iterative Discovery for Inbound/Outbound Analysis

**When to use**:
- ✅ Small cardinality (< 100 unique business units expected)
- ✅ Long time ranges (7-14+ days) where aggregations may timeout
- ✅ Need directional analysis (inbound vs outbound messages)
- ✅ Want progressive results and resilience to individual query failures

**Why this works better than composite aggregation for long ranges**:
- No aggregation computation overhead on millions of documents
- Each query is simple, fast, and cacheable
- Lower risk of timeouts with 14+ day time ranges
- Can track progress incrementally

**Algorithm Overview**:
1. Discover business units one at a time (fetch 1 document)
2. For each discovered unit, count inbound and outbound messages separately
3. Exclude already-processed units from next discovery query
4. Continue until no documents remain

---

#### Query Template 4A: Discovery Query (Find Next Business Unit)

**Purpose**: Discover the next business unit that hasn't been processed yet.

```json
{
  "size": 1,
  "query": {
    "bool": {
      "must": [
        {
          "bool": {
            "should": [
              {"match_phrase": {"message": "Message was created."}},
              {"match_phrase": {"message": "Outbound message has been sent."}}
            ]
          }
        },
        {"term": {"ctxt_integration_type": "{{INTEGRATION_TYPE}}"}},
        {"range": {"@timestamp": {"gte": "now-7d", "lte": "now"}}},
        {"exists": {"field": "ctxt_business_unit_id"}}
      ],
      "must_not": [
        {"terms": {"ctxt_business_unit_id": [{{PROCESSED_UNIT_IDS}}]}}
      ]
    }
  },
  "_source": ["ctxt_business_unit_id"]
}
```

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type (e.g., "email", "chat", "whats-app")
- `{{PROCESSED_UNIT_IDS}}`: Array of already-processed unit IDs (e.g., `["4602639", "4600249"]`)
- First iteration: Use empty array `[]` or omit the `must_not` clause entirely

**Response**: Single document with `ctxt_business_unit_id` field.

**Termination**: When `hits.total.value == 0`, all business units have been discovered.

---

#### Query Template 4B: Inbound Message Count

**Purpose**: Count inbound messages ("Message was created.") for a specific business unit.

```json
{
  "size": 0,
  "query": {
    "bool": {
      "must": [
        {"match_phrase": {"message": "Message was created."}},
        {"term": {"ctxt_integration_type": "{{INTEGRATION_TYPE}}"}},
        {"range": {"@timestamp": {"gte": "now-7d", "lte": "now"}}},
        {"term": {"ctxt_business_unit_id": "{{BUSINESS_UNIT_ID}}"}}
      ]
    }
  },
  "track_total_hits": true
}
```

**Placeholders**:
- `{{INTEGRATION_TYPE}}`: Integration type
- `{{BUSINESS_UNIT_ID}}`: The business unit ID to count (e.g., "4602639")

**Note**: `ctxt_business_unit_id` is numeric, so do NOT use `.keyword` suffix.

**Response**: `hits.total.value` contains the inbound message count.

---

#### Query Template 4C: Outbound Message Count

**Purpose**: Count outbound messages ("Outbound message has been sent.") for a specific business unit.

```json
{
  "size": 0,
  "query": {
    "bool": {
      "must": [
        {"match_phrase": {"message": "Outbound message has been sent."}},
        {"term": {"ctxt_integration_type": "{{INTEGRATION_TYPE}}"}},
        {"range": {"@timestamp": {"gte": "now-7d", "lte": "now"}}},
        {"term": {"ctxt_business_unit_id": "{{BUSINESS_UNIT_ID}}"}}
      ]
    }
  },
  "track_total_hits": true
}
```

**Placeholders**: Same as Template 4B.

**Response**: `hits.total.value` contains the outbound message count.

---

#### Complete Algorithm Workflow

```python
processed_units = []
results = {}

while True:
    # Step 1: Discover next business unit (Template 4A)
    discover_response = query_discovery(
        integration_type="email",
        timeframe="now-7d",
        exclude_units=processed_units
    )

    if discover_response.hits.total.value == 0:
        break  # All units discovered

    unit_id = discover_response.hits.hits[0]._source.ctxt_business_unit_id

    # Step 2: Count inbound messages (Template 4B)
    inbound_count = query_inbound_count(
        integration_type="email",
        timeframe="now-7d",
        unit_id=unit_id
    ).hits.total.value

    # Step 3: Count outbound messages (Template 4C)
    outbound_count = query_outbound_count(
        integration_type="email",
        timeframe="now-7d",
        unit_id=unit_id
    ).hits.total.value

    # Step 4: Store results
    results[unit_id] = {
        "inbound": inbound_count,
        "outbound": outbound_count,
        "total": inbound_count + outbound_count,
        "ratio": inbound_count / outbound_count if outbound_count > 0 else None
    }

    processed_units.append(unit_id)
    print(f"Unit {len(processed_units)}: {unit_id} = {inbound_count} in, {outbound_count} out")

print(f"\nTotal business units: {len(results)}")
print(f"Total requests: {len(results) * 3}")  # 1 discovery + 2 counts per unit
```

---

#### Parameter Mapping

**Region Selection** (MCP Server):
- **NA1 Production**: `mcp__ic-na1-prod-kibana__execute_kb_api`
- **EU1 Production**: `mcp__ic-eu1-prod-kibana__execute_kb_api`
- **AU1 Production**: `mcp__ic-au1-prod-kibana__execute_kb_api`
- **NA1 Dev/Test/Staging**: Use corresponding MCP server from `allowed-tools`

**Timeframe Syntax**:
- **Last 4 hours**: `"gte": "now-4h", "lte": "now"`
- **Last 7 days**: `"gte": "now-7d", "lte": "now"`
- **Last 14 days**: `"gte": "now-14d", "lte": "now"`
- **Custom range**: `"gte": "2026-01-15T00:00:00Z", "lte": "2026-01-22T00:00:00Z"`

**Integration Type Values**:
- Email: `"email"`
- Chat: `"chat"`
- WhatsApp: `"whats-app"` (note: hyphenated)
- Voice: `"voice"`
- SMS: `"sms"`

---

#### Real-World Example: Email Traffic Analysis (7 Days, NA1 Production)

**Input Parameters**:
- Region: NA1 Production
- Timeframe: Last 7 days
- Integration: Email

**Results from Testing**:

| Business Unit | Inbound | Outbound | Total | Ratio | Discovery | Count Time |
|---------------|---------|----------|-------|-------|-----------|------------|
| 4602639 | 9,708 | 2,137 | 11,845 | 4.5:1 | 6.2s | 2.0s |
| 4600249 | 2,126 | 1,669 | 3,795 | 1.3:1 | 1.2s | 1.7s |
| 4601728 | 186 | 74 | 260 | 2.5:1 | 1.7s | 0.5s |
| 4601057 | 1 | 1 | 2 | 1:1 | 0.7s | 1.0s |
| 4597359 | 3 | 0 | 3 | N/A | 0.4s | 0.5s |
| 4603104 | 13 | 0 | 13 | N/A | 0.3s | 0.1s |
| **TOTALS** | **12,037** | **3,881** | **15,918** | **3.1:1** | **10.5s** | **5.8s** |

**Performance Summary**:
- Total execution time: ~16.3 seconds
- Total requests: 19 (6 discovery + 12 counts + 1 verification)
- Average per unit: ~2.7 seconds (3 queries per unit)
- No timeouts, no errors
- 6 unique business units discovered

**Key Insights**:
- 75.6% inbound, 24.4% outbound (3.1:1 ratio)
- Unit 4602639 accounts for 74% of all traffic
- Two units (4597359, 4603104) have no outbound messages

---

#### Decision Matrix: Composite vs Iterative

| Factor | Composite Aggregation | Iterative Discovery |
|--------|----------------------|---------------------|
| **Best for** | High cardinality (1000s of units) | Low cardinality (< 100 units) |
| **Time range** | Short ranges (1-4 hours) | Long ranges (7-14+ days) |
| **Directional analysis** | Requires sub-aggregations | Native support (separate queries) |
| **Performance** | 1-5 requests, 5-15 seconds | 100-200 requests, 30-60 seconds |
| **Timeout risk** | Higher with long ranges | Lower (simple queries) |
| **Progress tracking** | All or nothing | Incremental (see each unit) |
| **Failure resilience** | Single point of failure | Individual queries can fail |
| **Result completeness** | All units at once | Can stop early if needed |

**Use Composite When**:
- You need ALL business units quickly
- Short time range (< 4 hours)
- High cardinality (100s-1000s of units)
- Sub-aggregations needed (error rates, metrics)

**Use Iterative When**:
- Small cardinality (< 100 units expected)
- Long time range (7-14+ days)
- Need inbound/outbound distinction
- Risk of timeouts with composite approach
- Want to see progressive results

---

#### Performance Expectations (Iterative Approach)

| Business Units | Time Range | Total Requests | Expected Duration |
|----------------|------------|----------------|-------------------|
| 10 units | 7 days | 31 (10 discovery + 20 counts + 1 verification) | 5-10 seconds |
| 50 units | 7 days | 151 (50 discovery + 100 counts + 1 verification) | 25-40 seconds |
| 100 units | 14 days | 301 (100 discovery + 200 counts + 1 verification) | 50-90 seconds |

**Per-Unit Timing**:
- Discovery query: 0.5-2 seconds (varies with exclusion list size)
- Inbound count: 0.1-1.5 seconds
- Outbound count: 0.1-1.5 seconds
- **Total per unit**: ~1-5 seconds (3 queries)

**Optimization Tips**:
1. First discovery is slowest (cold cache) - expect 4-6 seconds
2. Subsequent discoveries get faster (0.2-2 seconds)
3. Count queries are fastest for low-traffic units (< 0.5s)
4. High-traffic units (10K+ messages) still count in < 2 seconds

---

## Performance Expectations

| Scenario | Time Range | Expected Duration |
|----------|------------|-------------------|
| < 1,000 units | 1 hour | < 2 seconds |
| 1,000-10,000 units | 4 hours | 2-5 seconds |
| 10,000-100,000 units | 24 hours | 5-15 seconds |
| > 100,000 units | 24 hours | Use pagination (multiple requests) |

**Optimization strategies**:
1. **Progressive refinement**: Start with Template 1, add sub-aggregations only if needed
2. **Time range adjustment**: Start narrow (1 hour), expand if insufficient data
3. **Environment filtering**: Reduces dataset by ~75% (prod vs all environments)
4. **Pagination management**: Use page_size 50-100 for optimal performance

---

## Integration with Other Kibana Skills

This skill complements:

- **kibana-general-usage**: For initial log discovery and field validation
  - Use to validate integration type values and field existence
  - Fetch sample logs for specific business units identified here

- **kibana-efficiently-discover-unique-errors**: For error analysis in high-traffic units
  - After identifying high-traffic units, drill down into unique errors per unit
  - Focus error discovery on business units with high error rates

- **kibana-chat-flow-investigation**: For chat flow analysis per business unit
  - Use traffic aggregation to identify active chat business units
  - Then investigate specific chat flows for those units

- **sql-select-api-usage**: For enriching business units with tenant names and context
  - After discovering business unit IDs from Kibana, enrich with tenant data from SQL
  - Use batch lookup with IN clause for efficient enrichment of multiple units
  - Combine traffic metrics with tenant names for human-readable reports

**Example workflow**:
1. Use this skill (iterative discovery) to find all business units with email traffic
2. Use sql-select-api-usage (batch IN clause) to enrich all business units with tenant names
3. Combine Kibana traffic metrics with SQL tenant data for comprehensive report
4. For deeper analysis: use kibana-general-usage to fetch sample logs for specific units
5. If errors found: use kibana-efficiently-discover-unique-errors for error analysis
6. If chat-related: use kibana-chat-flow-investigation for detailed flow analysis

---

## Examples

### Example 1: Basic Email Traffic Aggregation

**Request**:
```bash
mcp__ic-na1-prod-kibana__execute_kb_api
  method: POST
  path: /api/console/proxy
  params:
    path: logstash-channel-*/_search
    method: POST
  body:
    size: 0
    query:
      bool:
        must:
          - term:
              ctxt_integration_type: email
          - range:
              @timestamp:
                gte: now-4h
                lte: now
    aggs:
      business_units:
        composite:
          size: 100
          sources:
            - business_unit_id:
                terms:
                  field: ctxt_business_unit_id.keyword
                  missing_bucket: true
```

**Interpretation**:
- Top business units by email traffic in last 4 hours
- Up to 100 results per page
- Includes units with missing business_unit_id

---

### Example 2: WhatsApp Units with Pagination

**First request** (same as Example 1, but for whatsapp and 24h time range):

**Response extract**:
```json
{
  "aggregations": {
    "business_units": {
      "after_key": {
        "business_unit_id": "15678"
      },
      "buckets": [ ... 100 buckets ... ]
    }
  }
}
```

**Second request** (add after parameter):
```bash
# ... same query as first request, but add:
    aggs:
      business_units:
        composite:
          size: 100
          after:
            business_unit_id: "15678"
          sources: [ ... ]
```

**Continue until**: Response has no `after_key` field (last page reached).

---

### Example 3: Chat Units with Error Rates

**Request**: Use Template 3 with integration_type "chat"

**Response extract**:
```json
{
  "buckets": [
    {
      "key": { "business_unit_id": "20001" },
      "doc_count": 12450,
      "error_count": { "doc_count": 342 },
      "error_rate": { "value": 2.75 },
      "avg_execution_time": { "value": 234.5 }
    },
    {
      "key": { "business_unit_id": "20002" },
      "doc_count": 8920,
      "error_count": { "doc_count": 892 },
      "error_rate": { "value": 10.0 },
      "avg_execution_time": { "value": 456.8 }
    }
  ]
}
```

**Interpretation**:
- Business unit 20001: 12,450 logs, 2.75% error rate, avg 234.5ms
- Business unit 20002: 8,920 logs, 10% error rate (high!), avg 456.8ms (slow!)

---

## Key Takeaways

1. **Composite aggregations** are designed for high-cardinality fields (millions of unique values)
2. **Always set "size": 0** in main query to skip document retrieval (critical optimization)
3. **Use .keyword suffix** for aggregation fields to ensure exact matching
4. **Pagination via after_key** enables processing unlimited business units
5. **Sub-aggregations add overhead** - use only when metrics are needed
6. **Time range and integration type filters** are required for efficient queries
7. **Start simple, add complexity** - use Template 1 first, then add sub-aggregations if needed

---

## References

- [Elasticsearch Composite Aggregation Docs](https://www.elastic.co/guide/en/elasticsearch/reference/current/search-aggregations-bucket-composite-aggregation.html)
- [Elasticsearch Bucket Script Aggregation](https://www.elastic.co/guide/en/elasticsearch/reference/current/search-aggregations-pipeline-bucket-script-aggregation.html)
- [Elasticsearch Bucket Selector Aggregation](https://www.elastic.co/guide/en/elasticsearch/reference/current/search-aggregations-pipeline-bucket-selector-aggregation.html)
