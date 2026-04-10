# Config File Reference

Config files live in `investigations/` or can be provided by the user.

## Full Config Format

```yaml
name: "investigation-name"
description: "What this investigation looks for"

spike_detection:
  index_pattern: "logstash-*"       # ES index pattern for spike queries (default: logstash-*)
  query:                            # ES bool query — what events constitute spikes
    bool:
      must:
        - term: { level: "ERROR" }
      must_not: []
  timestamp_field: "@timestamp"     # Field used for time bucketing
  histogram_interval_minutes: 30    # Bucket size for spike histogram
  time_range_hours: 24              # How far back to look
  min_consecutive_buckets: 1        # Min consecutive non-zero buckets = spike
  split_ratio: 0                    # Split spikes when count drops below ratio * peak (0=disabled, 0.15=recommended)
  segments_per_spike: 10            # How many time segments to split each spike into
  samples_per_segment: 5            # Random samples per segment
  sample_fields:                    # Extra fields to fetch during sampling
    - ctxt_execution_time

direct_investigation:
  index_pattern: "logstash-*"      # ES index pattern for direct log queries (default: logstash-*)
  timestamp_field: "@timestamp"    # Field used for time filtering (default: falls back to spike_detection.timestamp_field, then @timestamp)
  correlation_field: "request_uuid" # Field linking events to their full traces
  query:                            # Optional: custom query (use {{correlation_value}} placeholder)
                                    # Omit for "all logs" — fetches all entries for the correlation value
    bool:
      must:
        - term: { request_uuid: "{{correlation_value}}" }
  fields:                           # Fields to fetch
    - "@timestamp"
    - message
  sort:
    - "@timestamp": { order: "asc" }
  max_per_group: 500                # Max log entries per correlation value
  time_range_hours: 168              # How far back to search for logs (default: 168 = 7d)
  attributes:                       # Optional: fields to aggregate for distribution analysis
    - name: brand_id                # Logical attribute name (shown in report)
      fields: [brand_id, ctxt_brand_id]  # Try each field in order; use first non-empty value
    - name: sdk_platform
      fields: [ctxt_sdk_platform]
    - name: sdk_version
      fields: [ctxt_sdk_version]
```

## Attribute Aggregation Config (for Step 2D)

Used with `aggregate-attributes.sh`. Produces count tables rather than spike analysis.
A config can have **both** `spike_detection`/`direct_investigation` and `attribute_aggregation` sections,
or just one of them.

```yaml
attribute_aggregation:
  index_pattern: "logstash-lambda-*"  # ES index to query
  timestamp_field: "@timestamp"       # Field used for time filtering
  time_range_hours: 24                # Default look-back window (overridable with --time-range)
  top_n: 15                           # Default top N values per attribute (overridable with --top)
  query:                              # Filter: which events to count
    bool:
      must:
        - match_phrase: { message: "Websocket connection started." }
        - exists: { field: ctxt_brand_id }
  attributes:                         # Which fields to aggregate by
    - name: brand_id                  # Display name in output
      field: ctxt_brand_id            # ES field for terms aggregation (single field, not array)
    - name: sdk_platform
      field: ctxt_sdk_platform
    - name: sdk_version
      field: ctxt_sdk_version
```

> **`attributes.field` vs `direct_investigation.attributes.fields`**: aggregation uses a single ES field
> for `terms` aggregation; direct_investigation attribute extraction uses a `fields` array for fallback lookup.

---

## Creating New Investigation Configs

When a user describes a new investigation scenario, help them create a config:

1. **Understand the signal**: What events indicate a problem? (errors, slow responses, specific log messages)
2. **Build the spike query**: Translate to ES bool query with must/must_not/should
3. **Choose correlation**: What field links the spike event to its full trace? (request_uuid, ctxt_trace_id, etc.)
4. **Set thresholds**: Time range, interval, sample counts
5. **Save the config** to `investigations/` for reuse

## Common ES Query Patterns

```yaml
# Match specific log level
- term: { level: "ERROR" }

# Match message content
- match_phrase: { message: "Connection refused" }

# Match multiple possible messages
- bool:
    should:
      - match_phrase: { message: "timeout" }
      - match_phrase: { message: "timed out" }
    minimum_should_match: 1

# Filter by service
- term: { ctxt_service_name: "platform-backend" }
- term: { ctxt_immediate_service_identifier: "dfo-chat-integration" }

# Numeric threshold
- range: { ctxt_execution_time: { gt: 5000 } }

# Exclude noise
must_not:
  - match_phrase: { message: "health check" }
```
