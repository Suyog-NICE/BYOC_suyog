#!/usr/bin/env bash
# message-investigate.sh
# Search for logs matching a message pattern, extract correlation values,
# then fetch full related log traces for each match.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./message-investigate.sh <ENV> --config <path> --message "pattern" [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --config PATH      Path to investigation config YAML (required)
#   --message MSG      Message pattern to search for (required)
#   --match-type TYPE  Match type: "phrase" (default, exact phrase) or "match" (any word)
#   --time-range N     Look back N hours (default: from config or 24)
#   --max-matches N    Max initial matches to sample correlation values from (default: 100)
#   --output-dir DIR   Output directory (default: investigation-message-YYYYMMDD-HHMMSS)
#   --size N           Max log entries per correlation value (default: from config or 500)
#   -v                 Verbose
#   -vv                Very verbose
#
# How it works:
#   1. Search for log entries where the "message" field matches the given pattern
#   2. Extract unique correlation values (e.g. request_uuid, trace_id) from matches
#   3. Fetch full related logs for each correlation value (same as direct-investigate)
#
# Examples:
#   # Find logs with exact phrase and investigate their full traces
#   KIBANA_BASIC_AUTH="..." ./message-investigate.sh ic-na1-prod \
#     --config investigations/error-spikes.yml \
#     --message "Connection refused"
#
#   # Use word matching instead of phrase matching
#   KIBANA_BASIC_AUTH="..." ./message-investigate.sh ic-eu1-prod \
#     --config investigations/timeout-errors.yml \
#     --message "timeout gateway" --match-type match
#
#   # Limit to last 4 hours, max 20 matches
#   KIBANA_BASIC_AUTH="..." ./message-investigate.sh ic-na1-prod \
#     --config investigations/error-spikes.yml \
#     --message "NullPointerException" --time-range 4 --max-matches 20

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> --message \"pattern\" [OPTIONS]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
MESSAGE=""
MATCH_TYPE="phrase"
TIME_RANGE=""
TIME_RANGE_EXPLICIT=false
MAX_MATCHES=100
OUTPUT_DIR="investigation-message-$(date +%Y%m%d-%H%M%S)"
SIZE=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)       CONFIG_FILE="$2";  shift 2 ;;
        --message)      MESSAGE="$2";      shift 2 ;;
        --match-type)   MATCH_TYPE="$2";   shift 2 ;;
        --time-range)   TIME_RANGE="$2"; TIME_RANGE_EXPLICIT=true; shift 2 ;;
        --max-matches)  MAX_MATCHES="$2";  shift 2 ;;
        --output-dir)   OUTPUT_DIR="$2";   shift 2 ;;
        --size)         SIZE="$2";         shift 2 ;;
        -vv)            VERBOSITY=2;       shift ;;
        -v)             VERBOSITY=1;       shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]]  && { echo "ERROR: --config is required." >&2; exit 1; }
[[ -z "$MESSAGE" ]]      && { echo "ERROR: --message is required." >&2; exit 1; }
[[ -z "$TIME_RANGE" ]]   && TIME_RANGE=$(config_get_default "direct_investigation.time_range_hours" "24")
[[ -z "$SIZE" ]]          && SIZE=$(config_get_default "direct_investigation.max_per_group" "500")

# Read config
INVESTIGATION_NAME=$(config_get_default "name" "investigation")
INDEX_PATTERN=$(config_get_default "direct_investigation.index_pattern" "logstash-*")
TIMESTAMP_FIELD=$(config_get_default "direct_investigation.timestamp_field" "")
[[ -z "$TIMESTAMP_FIELD" ]] && TIMESTAMP_FIELD=$(config_get_default "spike_detection.timestamp_field" "@timestamp")
CORRELATION_FIELD=$(config_get_default "direct_investigation.correlation_field" "request_uuid")

KIBANA_URL=$(get_kibana_url "$ENV")

echo "================================================="
echo " Message investigation: ${INVESTIGATION_NAME}"
echo "================================================="
echo "  Environment  : $ENV"
echo "  Message      : \"$MESSAGE\""
echo "  Match type   : $MATCH_TYPE"
echo "  Time range   : last ${TIME_RANGE}h"
echo "  Max matches  : $MAX_MATCHES"
echo "  Correlation  : $CORRELATION_FIELD"
echo "  Output dir   : $OUTPUT_DIR"
echo "-------------------------------------------------"
echo ""

# Step 1: Search for matching messages and extract correlation values
echo "Searching for matching messages..."

MATCH_QUERY=$(python3 -c "
import json, sys

message = sys.argv[1]
match_type = sys.argv[2]
timestamp_field = sys.argv[3]
time_range = sys.argv[4]

if match_type == 'phrase':
    msg_clause = {'match_phrase': {'message': message}}
else:
    msg_clause = {'match': {'message': message}}

query = {
    'bool': {
        'must': [
            msg_clause,
            {'range': {timestamp_field: {'gte': f'now-{time_range}h'}}}
        ]
    }
}

print(json.dumps(query))
" "$MESSAGE" "$MATCH_TYPE" "$TIMESTAMP_FIELD" "$TIME_RANGE")

SEARCH_BODY=$(python3 -c "
import json, sys

query = json.loads(sys.argv[1])
correlation_field = sys.argv[2]
timestamp_field = sys.argv[3]
index_pattern = sys.argv[4]
max_matches = int(sys.argv[5])

body = {
    'params': {
        'index': index_pattern,
        'body': {
            'size': max_matches,
            '_source': [timestamp_field, 'message', correlation_field],
            'query': query,
            'sort': [{timestamp_field: {'order': 'desc'}}]
        }
    }
}

print(json.dumps(body))
" "$MATCH_QUERY" "$CORRELATION_FIELD" "$TIMESTAMP_FIELD" "$INDEX_PATTERN" "$MAX_MATCHES")

[[ $VERBOSITY -ge 2 ]] && echo "Search body: $SEARCH_BODY" >&2

RESPONSE=$(curl -sS -k --location \
    --connect-timeout 10 \
    --max-time 60 \
    "${KIBANA_URL}/internal/search/es" \
    --header 'kbn-xsrf: kibana header' \
    --header 'Content-Type: application/json' \
    --header "Authorization: Basic ${KIBANA_BASIC_AUTH}" \
    --data-raw "$SEARCH_BODY")

if [[ -z "$RESPONSE" ]]; then
    echo "ERROR: Empty response — curl failed (VPN/tunnel issue?)" >&2
    exit 1
fi

if ! echo "$RESPONSE" | jq -e '.rawResponse' > /dev/null 2>&1; then
    echo "ERROR: Unexpected response: $RESPONSE" >&2
    exit 1
fi

TOTAL_HITS=$(echo "$RESPONSE" | jq '.rawResponse.hits.total | if type == "number" then . else .value end // 0')
RETURNED=$(echo "$RESPONSE" | jq '.rawResponse.hits.hits | length')
echo "  Found $TOTAL_HITS matching log entries (returned $RETURNED)"

if [[ "$RETURNED" == "0" ]]; then
    echo ""
    echo "No matching messages found. Try:"
    echo "  - Broader message pattern"
    echo "  - Longer --time-range"
    echo "  - Different --match-type (phrase vs match)"
    exit 0
fi

# Extract unique correlation values
VALUES=$(echo "$RESPONSE" | jq -r --arg field "$CORRELATION_FIELD" '
    [.rawResponse.hits.hits[]._source[$field] // empty]
    | map(select(. != null and . != ""))
    | unique
    | .[]
')

VALUE_COUNT=$(echo "$VALUES" | grep -c . || true)

if [[ "$VALUE_COUNT" -eq 0 ]]; then
    echo ""
    echo "WARNING: Found matching messages but no correlation values in field '$CORRELATION_FIELD'."
    echo "Check that the correlation_field in your config matches the data."

    if [[ $VERBOSITY -ge 1 ]]; then
        echo ""
        echo "Sample messages found:"
        echo "$RESPONSE" | jq -r '.rawResponse.hits.hits[:5][]._source.message // "(no message)"' | head -5
    fi
    exit 1
fi

echo "  Extracted $VALUE_COUNT unique $CORRELATION_FIELD value(s)"

if [[ $VERBOSITY -ge 1 ]]; then
    echo ""
    echo "  Correlation values:"
    echo "$VALUES" | head -20 | sed 's/^/    /'
    [[ "$VALUE_COUNT" -gt 20 ]] && echo "    ... ($((VALUE_COUNT - 20)) more)"
fi

# Show sample messages
if [[ $VERBOSITY -ge 1 ]]; then
    echo ""
    echo "  Sample matching messages:"
    echo "$RESPONSE" | jq -r '.rawResponse.hits.hits[:3][]._source.message // "(no message)"' | head -3 | sed 's/^/    /'
fi

echo ""

# Step 2: Fetch related logs for each correlation value
mkdir -p "$OUTPUT_DIR"
cp "$CONFIG_FILE" "${OUTPUT_DIR}/config.yml"

VERB_FLAG=""
[[ $VERBOSITY -eq 1 ]] && VERB_FLAG="-v"
[[ $VERBOSITY -ge 2 ]] && VERB_FLAG="-vv"

FETCH_TIME_ARGS=()
[[ "$TIME_RANGE_EXPLICIT" == true ]] && FETCH_TIME_ARGS=(--time-range "$TIME_RANGE")

echo "$VALUES" | \
    KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
    "${SCRIPT_DIR}/fetch-related-logs.sh" "$ENV" \
    --config "$CONFIG_FILE" \
    --size "$SIZE" \
    --output-dir "$OUTPUT_DIR" \
    "${FETCH_TIME_ARGS[@]}" \
    ${VERB_FLAG:+"$VERB_FLAG"}

# Summary
FILE_COUNT=$(find "$OUTPUT_DIR" -maxdepth 1 -name "*.json" -not -name "attributes.json" | wc -l | tr -d ' ')
ENTRY_COUNT=0
if [[ "$FILE_COUNT" -gt 0 ]]; then
    ENTRY_COUNT=$(find "$OUTPUT_DIR" -maxdepth 1 -name "*.json" -not -name "attributes.json" -print0 \
        | xargs -0 jq -s '[.[] | length] | add // 0' 2>/dev/null || echo "?")
fi

echo ""
echo "================================================="
echo " Results"
echo "================================================="
echo "  Message       : \"$MESSAGE\""
echo "  Total matches : $TOTAL_HITS"
echo "  Corr. values  : $VALUE_COUNT"
echo "  Files written : $FILE_COUNT"
echo "  Total entries : $ENTRY_COUNT"
echo "  Output dir    : $OUTPUT_DIR"
echo "================================================="
