#!/usr/bin/env bash
# aggregate-attributes.sh
# Runs ES terms aggregations to show the distribution of attribute values for a given query.
# Unlike spike detection, this produces usage counts rather than anomaly detection —
# useful for questions like "which brands are most active?" or "what SDK versions are in use?".
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./aggregate-attributes.sh <ENV> --config <path> [OPTIONS]
#
# Arguments:
#   ENV           Environment key from developers-manifest environments.yml
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --config PATH       Path to investigation config YAML (required)
#   --time-range N      Look back N hours (default: from config or 24)
#   --top N             Top N values per attribute (default: from config or 15)
#   --compare           Also query the equivalent window 7 days prior for comparison
#   --output-dir DIR    Write aggregations.json to this directory (optional)
#   -v                  Verbose
#
# Output (stdout):
#   Formatted table of attribute distributions.
#   If --output-dir is given, also writes <DIR>/aggregations.json.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> [--time-range N] [--top N] [--compare] [--output-dir DIR] [-v]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
TIME_RANGE=""
TOP_N=""
COMPARE=false
OUTPUT_DIR=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)     CONFIG_FILE="$2"; shift 2 ;;
        --time-range) TIME_RANGE="$2";  shift 2 ;;
        --top)        TOP_N="$2";       shift 2 ;;
        --compare)    COMPARE=true;     shift ;;
        --output-dir) OUTPUT_DIR="$2";  shift 2 ;;
        -v)           VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }

[[ -z "$TIME_RANGE" ]] && TIME_RANGE=$(config_get_default "attribute_aggregation.time_range_hours" "24")
[[ -z "$TOP_N" ]]      && TOP_N=$(config_get_default "attribute_aggregation.top_n" "15")

INVESTIGATION_NAME=$(config_get_default "name" "investigation")
INDEX_PATTERN=$(config_get_default "attribute_aggregation.index_pattern" "logstash-*")
TIMESTAMP_FIELD=$(config_get_default "attribute_aggregation.timestamp_field" "@timestamp")
AGG_QUERY=$(config_build_es_query "attribute_aggregation.query")
ATTRIBUTES_JSON=$(config_get_json "attribute_aggregation.attributes")

if [[ "$AGG_QUERY" == "null" || -z "$AGG_QUERY" ]]; then
    echo "ERROR: attribute_aggregation.query is missing from config." >&2
    exit 1
fi
if [[ "$ATTRIBUTES_JSON" == "null" || -z "$ATTRIBUTES_JSON" ]]; then
    echo "ERROR: attribute_aggregation.attributes is missing from config." >&2
    exit 1
fi

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

echo "================================================="
echo " Attribute Aggregation: ${INVESTIGATION_NAME}"
echo "================================================="
echo "  Environment : $ENV  |  last ${TIME_RANGE}h  |  top ${TOP_N} values per attribute"
[[ "$COMPARE" == "true" ]] && echo "  Comparison  : same window 7 days ago (UTC)"
[[ $VERBOSITY -ge 1 ]] && echo "  Index       : $INDEX_PATTERN"
echo "-------------------------------------------------"
echo ""

# --- Build request body for a given time offset (0 = current, 168 = 7 days prior) ---
build_request() {
    local offset_h="$1"
    python3 -c "
import json, sys

user_query = json.loads(sys.argv[1])
time_range_h = int(sys.argv[2])
offset_h = int(sys.argv[3])
timestamp_field = sys.argv[4]
index_pattern = sys.argv[5]
attrs = json.loads(sys.argv[6])
top_n = int(sys.argv[7])

if offset_h == 0:
    gte = f'now-{time_range_h}h'
    lte = 'now'
else:
    gte = f'now-{offset_h + time_range_h}h'
    lte = f'now-{offset_h}h'

time_filter = {'range': {timestamp_field: {'gte': gte, 'lte': lte}}}

# Merge time filter into the user query
q = json.loads(json.dumps(user_query))  # deep copy
if 'bool' in q:
    must = q['bool'].get('must', [])
    q['bool']['must'] = (must if isinstance(must, list) else [must]) + [time_filter]
else:
    q = {'bool': {'must': [q, time_filter]}}

# One terms agg per attribute
aggs = {}
for attr in attrs:
    aggs['attr_' + attr['name']] = {'terms': {'field': attr.get('field', attr['name']), 'size': top_n}}

body = {
    'params': {
        'index': index_pattern,
        'body': {'size': 0, 'query': q, 'aggs': aggs}
    }
}
print(json.dumps(body))
" "$AGG_QUERY" "$TIME_RANGE" "$offset_h" "$TIMESTAMP_FIELD" "$INDEX_PATTERN" "$ATTRIBUTES_JSON" "$TOP_N"
}

# --- Run a single ES request ---
run_query() {
    local request_body="$1"
    curl -sS -k --location \
        --connect-timeout 10 \
        --max-time 120 \
        "${KIBANA_URL}/internal/search/es" \
        --header 'kbn-xsrf: kibana header' \
        --header 'Content-Type: application/json' \
        --header "Authorization: Basic ${BASIC_AUTH}" \
        --data-raw "$request_body"
}

# --- Fetch current period ---
echo "Fetching current period (last ${TIME_RANGE}h, UTC)..."
CURRENT_REQUEST=$(build_request 0)
CURRENT_RESPONSE=$(run_query "$CURRENT_REQUEST")

if [[ -z "$CURRENT_RESPONSE" ]] || ! echo "$CURRENT_RESPONSE" | jq -e '.rawResponse' > /dev/null 2>&1; then
    echo "ERROR: Unexpected response from Kibana:" >&2
    echo "$CURRENT_RESPONSE" >&2
    exit 1
fi

# --- Optionally fetch previous period (7 days prior, same window) ---
PREVIOUS_RESPONSE="null"
if [[ "$COMPARE" == "true" ]]; then
    echo "Fetching previous period (same ${TIME_RANGE}h window, 7 days ago, UTC)..."
    PREVIOUS_REQUEST=$(build_request $((7 * 24)))
    PREVIOUS_RESPONSE=$(run_query "$PREVIOUS_REQUEST")
    if [[ -z "$PREVIOUS_RESPONSE" ]] || ! echo "$PREVIOUS_RESPONSE" | jq -e '.rawResponse' > /dev/null 2>&1; then
        echo "WARN: Failed to fetch previous period — comparison disabled." >&2
        PREVIOUS_RESPONSE="null"
    fi
fi

echo ""

# --- Format results and write JSON ---
JSON_TMPFILE=$(mktemp)
trap 'rm -f "$JSON_TMPFILE"' EXIT

python3 -c "
import json, sys

current   = json.loads(sys.argv[1])
previous  = json.loads(sys.argv[2]) if sys.argv[2] != 'null' else None
attrs     = json.loads(sys.argv[3])
time_range = sys.argv[4]
compare   = sys.argv[5] == 'true'
env       = sys.argv[6]
json_path = sys.argv[7]

cur_aggs  = current.get('rawResponse', {}).get('aggregations', {})
prev_aggs = previous.get('rawResponse', {}).get('aggregations', {}) if previous else {}

total_hits = current.get('rawResponse', {}).get('hits', {}).get('total', {})
if isinstance(total_hits, dict):
    total_hits = total_hits.get('value', '?')

print(f'Total matching events (current period): {total_hits}')
print()

json_result = {'env': env, 'time_range_hours': int(time_range), 'compared_with_7d_prior': compare, 'attributes': {}}

for attr in attrs:
    name  = attr['name']
    field = attr.get('field', name)
    key   = 'attr_' + name

    cur_buckets  = cur_aggs.get(key, {}).get('buckets', [])
    prev_buckets = prev_aggs.get(key, {}).get('buckets', []) if compare else []
    prev_lookup  = {b['key']: b['doc_count'] for b in prev_buckets}

    print(f'--- {name} (field: {field}) ---')

    if compare:
        print(f'  {\"Value\":<35}  {\"Current\":>10}  {\"Previous\":>10}  {\"Change\":>10}')
        print(f'  {\"-\"*35}  {\"-\"*10}  {\"-\"*10}  {\"-\"*10}')
    else:
        print(f'  {\"Value\":<35}  {\"Count\":>10}')
        print(f'  {\"-\"*35}  {\"-\"*10}')

    attr_rows = []
    for b in cur_buckets:
        val = str(b['key'])
        cur = b['doc_count']
        prev = prev_lookup.get(b['key'], 0) if compare else None

        if compare:
            if prev and prev > 0:
                pct = (cur - prev) / prev * 100
                change = f'{pct:+.1f}%'
            elif cur > 0:
                change = 'new'
            else:
                change = '—'
            print(f'  {val:<35}  {cur:>10,}  {prev:>10,}  {change:>10}')
            attr_rows.append({'value': val, 'current': cur, 'previous': prev})
        else:
            print(f'  {val:<35}  {cur:>10,}')
            attr_rows.append({'value': val, 'current': cur})

    if not cur_buckets:
        print('  (no data)')

    print()
    json_result['attributes'][name] = attr_rows

with open(json_path, 'w') as f:
    json.dump(json_result, f, indent=2)
" "$CURRENT_RESPONSE" "$PREVIOUS_RESPONSE" "$ATTRIBUTES_JSON" "$TIME_RANGE" "$COMPARE" "$ENV" "$JSON_TMPFILE"

# --- Save JSON output if requested ---
if [[ -n "$OUTPUT_DIR" ]]; then
    mkdir -p "$OUTPUT_DIR"
    mv "$JSON_TMPFILE" "${OUTPUT_DIR}/aggregations.json"
    echo "Results written to: ${OUTPUT_DIR}/aggregations.json"
fi

echo "Done."
