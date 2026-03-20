#!/usr/bin/env bash
# fetch-related-logs.sh
# Fetches all related log entries for given correlation values (e.g. request_uuids, trace_ids).
# Uses the direct_investigation query from the config YAML.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./fetch-related-logs.sh <ENV> --config <path> [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --config PATH      Path to investigation config YAML (required)
#   --values VAL,...   Comma-separated list of correlation values to investigate
#   --size N           Max log entries per value (default: from config or 500)
#   --time-range N     Look back N hours (default: from config or 168)
#   --output-dir DIR   Directory to write per-value JSON files (required)
#   -v                 Verbose
#   -vv                Very verbose
#
# Input (if --values not provided):
#   Read correlation values from stdin, one per line.
#   Supports plain values or verbose output from sample-from-spikes.sh.
#
# Output:
#   One file per correlation value: <output-dir>/<value>.json
#   Each file is a JSON array of log entries sorted by timestamp.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> [--values VAL,...] [--size N] [--time-range N] --output-dir DIR [-v|-vv]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
VALUES_RAW=""
SIZE=""
OUTPUT_DIR=""
TIME_RANGE=""
FROM_TS=""
TO_TS=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)      CONFIG_FILE="$2"; shift 2 ;;
        --values)      VALUES_RAW="$2";  shift 2 ;;
        --size)        SIZE="$2";        shift 2 ;;
        --output-dir)  OUTPUT_DIR="$2";  shift 2 ;;
        --time-range)  TIME_RANGE="$2";  shift 2 ;;
        --from-ts)     FROM_TS="$2";     shift 2 ;;
        --to-ts)       TO_TS="$2";       shift 2 ;;
        -vv)           VERBOSITY=2;      shift ;;
        -v)            VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }
[[ -z "$SIZE" ]]        && SIZE=$(config_get_default "direct_investigation.max_per_group" "500")
[[ -z "$TIME_RANGE" ]]  && TIME_RANGE=$(config_get_default "direct_investigation.time_range_hours" "168")
[[ -z "$OUTPUT_DIR" ]]  && { echo "ERROR: --output-dir is required." >&2; exit 1; }

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

# --- Read config ---
INDEX_PATTERN=$(config_get_default "direct_investigation.index_pattern" "logstash-*")
TIMESTAMP_FIELD=$(config_get_default "direct_investigation.timestamp_field" "")
[[ -z "$TIMESTAMP_FIELD" ]] && TIMESTAMP_FIELD=$(config_get_default "spike_detection.timestamp_field" "@timestamp")
CORRELATION_FIELD=$(config_get_default "direct_investigation.correlation_field" "request_uuid")
RELATED_QUERY_TEMPLATE=$(config_get_json "direct_investigation.query")
RELATED_FIELDS_JSON=$(config_get_json "direct_investigation.fields")
RELATED_SORT_JSON=$(config_get_json "direct_investigation.sort")

# Defaults if not specified in config
if [[ "$RELATED_FIELDS_JSON" == "null" || -z "$RELATED_FIELDS_JSON" ]]; then
    RELATED_FIELDS_JSON="[\"${TIMESTAMP_FIELD}\", \"message\"]"
fi
if [[ "$RELATED_SORT_JSON" == "null" || -z "$RELATED_SORT_JSON" ]]; then
    RELATED_SORT_JSON="[{\"${TIMESTAMP_FIELD}\": {\"order\": \"asc\"}}]"
fi

# --- Collect correlation values ---
if [[ -n "$VALUES_RAW" ]]; then
    mapfile -t VALUES < <(echo "$VALUES_RAW" | tr ',; ' '\n' | grep -v '^$')
else
    if [[ -t 0 ]]; then
        echo "ERROR: No --values provided and stdin is a terminal." >&2
        exit 1
    fi
    mapfile -t VALUES < <(
        while IFS= read -r line; do
            # Extract first non-empty token (the correlation value)
            echo "$line" | awk '{print $1}' | grep -v '^$'
        done | grep -v '^$'
    )
fi

if [[ "${#VALUES[@]}" -eq 0 ]]; then
    echo "ERROR: No valid correlation values found in input." >&2
    exit 1
fi

# Deduplicate
mapfile -t VALUES < <(printf '%s\n' "${VALUES[@]}" | sort -u)

mkdir -p "$OUTPUT_DIR"

if [[ $VERBOSITY -ge 1 ]]; then
    echo "=================================================" >&2
    echo " Related logs fetcher" >&2
    echo "=================================================" >&2
    echo "  Environment : $ENV" >&2
    echo "  Correlation : $CORRELATION_FIELD (${#VALUES[@]} values)" >&2
    echo "  Max size    : $SIZE per value" >&2
    echo "  Time range  : last ${TIME_RANGE}h" >&2
    echo "  Output dir  : $OUTPUT_DIR" >&2
    echo "-------------------------------------------------" >&2
    echo "" >&2
fi

# --- Per-value fetch function ---
fetch_one() {
    local val="$1"
    local out_file="${OUTPUT_DIR}/${val}.json"

    # Build query: replace {{correlation_value}} placeholder or use simple term query
    local query
    query=$(python3 -c "
import json, sys

template_str = sys.argv[1]
correlation_field = sys.argv[2]
correlation_value = sys.argv[3]
time_range = sys.argv[4]
timestamp_field = sys.argv[5]
from_ts = sys.argv[6]
to_ts = sys.argv[7]

if from_ts and to_ts:
    time_filter = {'range': {timestamp_field: {'gte': from_ts, 'lte': to_ts}}}
else:
    time_filter = {'range': {timestamp_field: {'gte': f'now-{time_range}h'}}}

if template_str == 'null' or not template_str.strip():
    # No custom query template — build a simple term query
    query = {
        'bool': {
            'must': [
                {'term': {correlation_field: correlation_value}},
                time_filter
            ]
        }
    }
else:
    query = json.loads(template_str)
    # Replace {{correlation_value}} placeholder in the serialized form
    query_str = json.dumps(query).replace('{{correlation_value}}', correlation_value)
    query = json.loads(query_str)
    # Add time range filter
    if 'bool' in query:
        if 'must' not in query['bool']:
            query['bool']['must'] = []
        if isinstance(query['bool']['must'], list):
            query['bool']['must'].append(time_filter)
    else:
        # Wrap non-bool query in a bool.must with time range
        query = {
            'bool': {
                'must': [query, time_filter]
            }
        }

print(json.dumps(query))
" "$RELATED_QUERY_TEMPLATE" "$CORRELATION_FIELD" "$val" "$TIME_RANGE" "$TIMESTAMP_FIELD" "${FROM_TS:-}" "${TO_TS:-}")

    local request_body
    request_body=$(python3 -c "
import json, sys

query = json.loads(sys.argv[1])
fields = json.loads(sys.argv[2])
sort_spec = json.loads(sys.argv[3])
index_pattern = sys.argv[4]
size = int(sys.argv[5])

body = {
    'params': {
        'index': index_pattern,
        'body': {
            'size': size,
            '_source': fields,
            'query': query,
            'sort': sort_spec
        }
    }
}

print(json.dumps(body))
" "$query" "$RELATED_FIELDS_JSON" "$RELATED_SORT_JSON" "$INDEX_PATTERN" "$SIZE")

    local response=""
    local attempt
    for attempt in 1 2 3; do
        response=$(curl -sS -k --location \
            --connect-timeout 10 \
            --max-time 60 \
            "${KIBANA_URL}/internal/search/es" \
            --header 'kbn-xsrf: kibana header' \
            --header 'Content-Type: application/json' \
            --header "Authorization: Basic ${BASIC_AUTH}" \
            --data-raw "$request_body" 2>&1) || true

        if [[ -n "$response" ]] && echo "$response" | jq -e '.rawResponse' > /dev/null 2>&1; then
            break
        fi

        if [[ "$attempt" -lt 3 ]]; then
            [[ $VERBOSITY -ge 1 ]] && echo "  [$val] attempt $attempt failed, retrying..." >&2
            sleep $(( attempt * 2 ))
        else
            if [[ -z "$response" ]]; then
                echo "ERROR [$val]: Empty response after 3 attempts — curl failed" >&2
            else
                echo "ERROR [$val]: Unexpected response after 3 attempts: $response" >&2
            fi
            return 1
        fi
    done

    if [[ $VERBOSITY -ge 2 ]]; then
        echo "Raw response for $val:" >&2
        echo "$response" | jq '.rawResponse' >&2
    fi

    local fetched
    fetched=$(echo "$response" | jq '.rawResponse.hits.hits | length')

    if [[ "$fetched" == "0" ]]; then
        [[ $VERBOSITY -ge 1 ]] && echo "  [$val] no log entries found" >&2
        echo "[]" > "$out_file"
        return 0
    fi

    # Extract source fields, sorted by timestamp
    echo "$response" | jq --arg ts "$TIMESTAMP_FIELD" '
        [.rawResponse.hits.hits[]._source]
        | sort_by(.[$ts])
    ' > "$out_file"

    [[ $VERBOSITY -ge 1 ]] && echo "  [$val] ${fetched} entries -> $(basename "$out_file")" >&2
}

# Variables and functions are available in backgrounded subshells (fork inherits them)

# --- Launch fetches in parallel ---
PIDS=()
for val in "${VALUES[@]}"; do
    fetch_one "$val" &
    PIDS+=($!)
done

FAILED=0
for pid in "${PIDS[@]}"; do
    if ! wait "$pid"; then
        FAILED=$(( FAILED + 1 ))
    fi
done

# --- Summary ---
FILE_COUNT=$(find "$OUTPUT_DIR" -maxdepth 1 -name "*.json" -not -name "attributes.json" | wc -l | tr -d ' ')
ENTRY_COUNT=0
if [[ "$FILE_COUNT" -gt 0 ]]; then
    ENTRY_COUNT=$(find "$OUTPUT_DIR" -maxdepth 1 -name "*.json" -not -name "attributes.json" -print0 \
        | xargs -0 jq -s '[.[] | length] | add // 0' 2>/dev/null || echo "?")
fi

if [[ $VERBOSITY -ge 1 ]]; then
    echo "" >&2
    echo "Done: ${FILE_COUNT} file(s) written, ${ENTRY_COUNT} total log entries" >&2
    [[ "$FAILED" -gt 0 ]] && echo "WARNING: ${FAILED} fetch(es) failed" >&2
fi

# --- Attribute distribution analysis ---
ATTRIBUTES_JSON=$(config_get_json "direct_investigation.attributes")

if [[ "$ATTRIBUTES_JSON" != "null" && -n "$ATTRIBUTES_JSON" && "$FILE_COUNT" -gt 0 ]]; then
    python3 -c "
import json, sys
from pathlib import Path
from collections import Counter

attrs = json.loads(sys.argv[1])
output_dir = Path(sys.argv[2])

files = [f for f in sorted(output_dir.glob('*.json')) if f.name != 'attributes.json']
result = {}

for attr in attrs:
    name = attr.get('name', 'unknown')
    fields = attr.get('fields', [])
    counts = Counter()

    for f in files:
        try:
            entries = json.loads(f.read_text())
        except Exception:
            continue
        if not isinstance(entries, list):
            continue
        for entry in entries:
            val = None
            for field in fields:
                v = entry.get(field)
                if v is not None and str(v).strip():
                    val = str(v)
                    break
            counts[val if val else '(none)'] += 1

    result[name] = dict(counts.most_common(20))

out_path = output_dir / 'attributes.json'
out_path.write_text(json.dumps(result, indent=2))
" "$ATTRIBUTES_JSON" "$OUTPUT_DIR" 2>/dev/null \
    && [[ $VERBOSITY -ge 1 ]] && echo "  Attribute distributions written to attributes.json" >&2 || true
fi

[[ "$FAILED" -gt 0 ]] && exit 1
exit 0
