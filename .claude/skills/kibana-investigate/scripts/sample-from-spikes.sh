#!/usr/bin/env bash
# sample-from-spikes.sh
# Samples events from spike time windows using configurable ES queries.
# Extracts correlation field values (e.g. request_uuid, ctxt_trace_id) for log fetching.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" CONFIG_FILE="<path>" ./sample-from-spikes.sh <ENV> [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#   CONFIG_FILE         Path to investigation config YAML (required)
#
# Options:
#   --from TIMESTAMP  Start of time range, ISO8601
#   --to TIMESTAMP    End of time range, ISO8601
#   --segments N      Number of time segments to divide spike into (default: from config or 10)
#   --count N         Number of random samples per segment (default: from config or 5)
#   -v                Verbose
#   -vv               Very verbose
#
# Input (if --from/--to not provided):
#   Pipe spike periods from detect-spikes.sh (lines starting with "  !! SPIKE ...")
#
# Output (stdout):
#   One correlation value per line (e.g. request_uuid values)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> [--from TS] [--to TS] [--segments N] [--count N] [-v|-vv]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
FROM=""
TO=""
SEGMENTS=""
COUNT=""
SAMPLES_DIR=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)     CONFIG_FILE="$2"; shift 2 ;;
        --from)       FROM="$2";        shift 2 ;;
        --to)         TO="$2";          shift 2 ;;
        --segments)   SEGMENTS="$2";    shift 2 ;;
        --count)      COUNT="$2";       shift 2 ;;
        --output-dir) SAMPLES_DIR="$2"; shift 2 ;;
        -vv)          VERBOSITY=2;      shift ;;
        -v)           VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }

[[ -z "$SEGMENTS" ]] && SEGMENTS=$(config_get_default "spike_detection.segments_per_spike" "10")
[[ -z "$COUNT" ]]    && COUNT=$(config_get_default "spike_detection.samples_per_segment" "5")

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

# --- Read config ---
INDEX_PATTERN=$(config_get_default "spike_detection.index_pattern" "logstash-*")
TIMESTAMP_FIELD=$(config_get_default "spike_detection.timestamp_field" "@timestamp")
CORRELATION_FIELD=$(config_get_default "direct_investigation.correlation_field" "request_uuid")
SPIKE_QUERY=$(config_build_es_query "spike_detection.query")

# Additional fields to fetch alongside the correlation field
EXTRA_FIELDS_JSON=$(config_get_json "spike_detection.sample_fields")
if [[ "$EXTRA_FIELDS_JSON" == "null" || -z "$EXTRA_FIELDS_JSON" ]]; then
    EXTRA_FIELDS_JSON="[]"
fi

# --- Resolve time range ---
if [[ -z "$FROM" || -z "$TO" ]]; then
    if [[ -t 0 ]]; then
        echo "ERROR: No --from/--to provided and stdin is a terminal." >&2
        exit 1
    fi

    ALL_TIMESTAMPS=()
    SPIKE_INTERVAL_MIN=0
    while IFS= read -r line; do
        line=$(echo "$line" | sed 's/^[[:space:]]*//' | sed 's/^!! //' | sed 's/^SPIKE //')

        if [[ "$line" =~ interval=([0-9]+)m ]]; then
            SPIKE_INTERVAL_MIN="${BASH_REMATCH[1]}"
        fi

        if [[ "$line" =~ ([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z)[[:space:]]*-\>[[:space:]]*([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z) ]]; then
            ALL_TIMESTAMPS+=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}")
        elif [[ "$line" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z) ]]; then
            ALL_TIMESTAMPS+=("${BASH_REMATCH[1]}")
        fi
    done

    if [[ ${#ALL_TIMESTAMPS[@]} -eq 0 ]]; then
        echo "ERROR: No valid timestamps found in stdin input." >&2
        exit 1
    fi

    SORTED=$(printf '%s\n' "${ALL_TIMESTAMPS[@]}" | sort)
    FROM=$(echo "$SORTED" | head -n1)
    TO=$(echo "$SORTED" | tail -n1)

    if [[ "$SPIKE_INTERVAL_MIN" -gt 0 ]]; then
        TO_EPOCH_TMP=$(date -d "$TO" +%s%3N 2>/dev/null || \
            python3 -c "from datetime import datetime,timezone; import sys; s=sys.argv[1].replace('Z','+00:00'); print(int(datetime.fromisoformat(s).timestamp()*1000))" "$TO")
        TO_EPOCH_TMP=$(( TO_EPOCH_TMP + SPIKE_INTERVAL_MIN * 60 * 1000 ))
        TO=$(date -d "@$(( TO_EPOCH_TMP / 1000 ))" -u +'%Y-%m-%dT%H:%M:%S.000Z' 2>/dev/null || \
            python3 -c "from datetime import datetime,timezone; import sys; print(datetime.fromtimestamp(int(sys.argv[1])/1000,tz=timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.000Z'))" "$TO_EPOCH_TMP")
    fi
fi

echo "================================================="
echo " Spike sampler"
echo "================================================="
echo "  Environment : $ENV  |  from: $FROM  |  to: $TO"
echo "  Sampling    : $SEGMENTS segments x $COUNT samples  |  field: ${CORRELATION_FIELD}"
if [[ $VERBOSITY -ge 1 ]]; then
    echo "  Kibana URL  : $KIBANA_URL"
fi
echo "-------------------------------------------------"
echo ""

# --- Calculate per-segment interval ---
FROM_EPOCH=$(date -d "$FROM" +%s%3N 2>/dev/null || \
    python3 -c "from datetime import datetime,timezone; import sys; s=sys.argv[1].replace('Z','+00:00'); print(int(datetime.fromisoformat(s).timestamp()*1000))" "$FROM")
TO_EPOCH=$(date -d "$TO" +%s%3N 2>/dev/null || \
    python3 -c "from datetime import datetime,timezone; import sys; s=sys.argv[1].replace('Z','+00:00'); print(int(datetime.fromisoformat(s).timestamp()*1000))" "$TO")

RANGE_MS=$(( TO_EPOCH - FROM_EPOCH ))
INTERVAL_MS=$(( RANGE_MS / SEGMENTS ))
[[ "$INTERVAL_MS" -lt 60000 ]] && INTERVAL_MS=60000

# --- Build query with time range ---
FULL_QUERY=$(python3 -c "
import json, sys

spike_query = json.loads(sys.argv[1])
timestamp_field = sys.argv[2]
ts_from = sys.argv[3]
ts_to = sys.argv[4]

time_filter = {
    'range': {
        timestamp_field: {
            'gte': ts_from,
            'lte': ts_to
        }
    }
}

if 'bool' in spike_query:
    if 'must' not in spike_query['bool']:
        spike_query['bool']['must'] = []
    if isinstance(spike_query['bool']['must'], list):
        spike_query['bool']['must'].append(time_filter)
    else:
        spike_query['bool']['must'] = [spike_query['bool']['must'], time_filter]
else:
    spike_query = {'bool': {'must': [spike_query, time_filter]}}

print(json.dumps(spike_query))
" "$SPIKE_QUERY" "$TIMESTAMP_FIELD" "$FROM" "$TO")

# Build _source fields list
SOURCE_FIELDS=$(python3 -c "
import json, sys
correlation = sys.argv[1]
timestamp = sys.argv[2]
extra = json.loads(sys.argv[3])
fields = [correlation, timestamp] + extra
print(json.dumps(list(set(fields))))
" "$CORRELATION_FIELD" "$TIMESTAMP_FIELD" "$EXTRA_FIELDS_JSON")

# When writing fallback sample files, include message and log_level for richer analysis
if [[ -n "$SAMPLES_DIR" ]]; then
    SOURCE_FIELDS=$(python3 -c "
import json, sys
fields = json.loads(sys.argv[1])
for f in ['message', 'log_level']:
    if f not in fields:
        fields.append(f)
print(json.dumps(fields))
" "$SOURCE_FIELDS")
    mkdir -p "$SAMPLES_DIR"
fi
SAMPLES_FILE_PREFIX="sample_$$"

REQUEST_BODY=$(python3 -c "
import json, sys

query = json.loads(sys.argv[1])
source_fields = json.loads(sys.argv[2])
index_pattern = sys.argv[3]
timestamp_field = sys.argv[4]
interval_ms = sys.argv[5]
ts_from = sys.argv[6]
ts_to = sys.argv[7]
count = int(sys.argv[8])

body = {
    'params': {
        'index': index_pattern,
        'body': {
            'size': 0,
            'query': query,
            'aggs': {
                'time_segments': {
                    'date_histogram': {
                        'field': timestamp_field,
                        'fixed_interval': f'{interval_ms}ms',
                        'extended_bounds': {'min': ts_from, 'max': ts_to}
                    },
                    'aggs': {
                        'samples': {
                            'top_hits': {
                                'size': count,
                                '_source': source_fields
                            }
                        }
                    }
                }
            }
        }
    }
}

print(json.dumps(body))
" "$FULL_QUERY" "$SOURCE_FIELDS" "$INDEX_PATTERN" "$TIMESTAMP_FIELD" "$INTERVAL_MS" "$FROM" "$TO" "$COUNT")

echo "Fetching from Kibana (${SEGMENTS} segments of ~$(( INTERVAL_MS / 60000 ))m each, ${COUNT} sample(s)/segment)..."

RESPONSE=$(curl -sS -k --location \
    --connect-timeout 10 \
    --max-time 120 \
    "${KIBANA_URL}/internal/search/es" \
    --header 'kbn-xsrf: kibana header' \
    --header 'Content-Type: application/json' \
    --header "Authorization: Basic ${BASIC_AUTH}" \
    --data-raw "$REQUEST_BODY")

if [[ -z "$RESPONSE" ]]; then
    echo "ERROR: Empty response." >&2
    exit 1
fi

if ! echo "$RESPONSE" | jq -e '.rawResponse' > /dev/null 2>&1; then
    echo "ERROR: Unexpected response from Kibana:" >&2
    echo "$RESPONSE" >&2
    exit 1
fi

TOTAL=$(echo "$RESPONSE" | jq -r '.rawResponse.hits.total | if type == "number" then . else .value end')
TOOK=$(echo "$RESPONSE" | jq -r '.rawResponse.took')
NON_EMPTY_BUCKETS=$(echo "$RESPONSE" | jq '[.rawResponse.aggregations.time_segments.buckets[] | select(.doc_count > 0)] | length')

echo "Query completed in ${TOOK}ms — ${TOTAL} total matches across ${NON_EMPTY_BUCKETS} non-empty segment(s)"
echo ""

if [[ "$TOTAL" == "0" ]]; then
    echo "No matching events found in the given time range."
    exit 0
fi

if [[ $VERBOSITY -ge 2 ]]; then
    echo "Raw aggregation buckets:"
    echo "$RESPONSE" | jq '.rawResponse.aggregations.time_segments.buckets'
    echo ""
fi

# --- Pick random samples per segment ---
SAMPLED=()
GLOBAL_SAMPLE_IDX=0
while IFS= read -r bucket; do
    hits_count=$(echo "$bucket" | jq '.samples.hits.hits | length')
    if [[ "$hits_count" -gt 0 ]]; then
        pick_count=$(( COUNT < hits_count ? COUNT : hits_count ))
        AVAILABLE=()
        for (( i=0; i<hits_count; i++ )); do AVAILABLE+=("$i"); done
        for (( k=0; k<pick_count; k++ )); do
            r=$(( RANDOM % ${#AVAILABLE[@]} ))
            idx="${AVAILABLE[$r]}"
            AVAILABLE=("${AVAILABLE[@]:0:$r}" "${AVAILABLE[@]:$((r+1))}")
            if [[ $VERBOSITY -ge 1 ]]; then
                line=$(echo "$bucket" | jq -r --argjson idx "$idx" --arg cf "$CORRELATION_FIELD" --arg tf "$TIMESTAMP_FIELD" \
                    '.samples.hits.hits[$idx]._source | "\(.[$cf])  \(.[$tf])  \(to_entries | map(select(.key != $cf and .key != $tf)) | map("\(.key)=\(.value)") | join("  "))"')
            else
                line=$(echo "$bucket" | jq -r --argjson idx "$idx" --arg cf "$CORRELATION_FIELD" \
                    '.samples.hits.hits[$idx]._source[$cf]')
            fi
            SAMPLED+=("$line")
            # Write full event source to file for fallback use when related logs are empty
            if [[ -n "$SAMPLES_DIR" ]]; then
                GLOBAL_SAMPLE_IDX=$(( GLOBAL_SAMPLE_IDX + 1 ))
                echo "$bucket" | jq --argjson idx "$idx" '[.samples.hits.hits[$idx]._source]' \
                    > "${SAMPLES_DIR}/${SAMPLES_FILE_PREFIX}_${GLOBAL_SAMPLE_IDX}.json"
            fi
        done
    fi
done < <(echo "$RESPONSE" | jq -c '.rawResponse.aggregations.time_segments.buckets[] | select(.doc_count > 0)')

MAX_SAMPLES=$(( SEGMENTS * COUNT ))
if [[ "${#SAMPLED[@]}" -gt "$MAX_SAMPLES" ]]; then
    SAMPLED=("${SAMPLED[@]:0:$MAX_SAMPLES}")
fi

echo "Sampled ${#SAMPLED[@]} ${CORRELATION_FIELD}(s):"
echo "------------------------------------------------------------------"
for line in "${SAMPLED[@]}"; do
    echo "  $line"
done

echo ""
echo "Done."
