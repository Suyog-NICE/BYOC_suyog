#!/usr/bin/env bash
# detect-spikes.sh
# Generic spike detection using configurable ES queries from a YAML config file.
# Finds time periods where the count of matching events exceeds normal levels.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" CONFIG_FILE="<path>" ./detect-spikes.sh <ENV> [OPTIONS]
#
# Arguments:
#   ENV           Environment key from developers-manifest environments.yml (e.g. ic-na1-prod)
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#   CONFIG_FILE         Path to investigation config YAML (required)
#
# Options:
#   --period N        Min consecutive non-zero buckets to flag as spike (default: from config or 1)
#   --time-range N    Look back N hours (default: from config or 24)
#   --interval N      Histogram bucket interval in minutes (default: from config or 30)
#   --split-ratio N   Split a spike when count drops below N * local peak (0..1, default: from config or 0)
#                     0 = disabled (original behaviour). E.g. 0.15 splits when count < 15% of peak.
#   -v                Verbose: print statistics and full non-zero histogram
#   -vv               Very verbose: print all buckets including zeros
#
# Output (stdout):
#   Lines starting with "  !! SPIKE <start> -> <end>  total=N  buckets=N  interval=Nm  duration_s=N"
#   All timestamps are UTC. duration_s is pre-computed from bucket epoch ms values.
#   These can be piped to sample-from-spikes.sh.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

# --- Dependency checks ---
for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

# --- Argument parsing ---
if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> [--period N] [--time-range N] [--interval N] [-v|-vv]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH environment variable is not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
PERIOD=""
TIME_RANGE=""
INTERVAL=""
SPLIT_RATIO=""
FROM_TS=""
TO_TS=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)      CONFIG_FILE="$2"; shift 2 ;;
        --period)      PERIOD="$2";      shift 2 ;;
        --time-range)  TIME_RANGE="$2";  shift 2 ;;
        --interval)    INTERVAL="$2";    shift 2 ;;
        --split-ratio) SPLIT_RATIO="$2"; shift 2 ;;
        --from-ts)     FROM_TS="$2";     shift 2 ;;
        --to-ts)       TO_TS="$2";       shift 2 ;;
        -vv)          VERBOSITY=2;      shift ;;
        -v)           VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }

# Read defaults from config where CLI didn't override
[[ -z "$PERIOD" ]]      && PERIOD=$(config_get_default "spike_detection.min_consecutive_buckets" "1")
[[ -z "$TIME_RANGE" ]]  && TIME_RANGE=$(config_get_default "spike_detection.time_range_hours" "24")
[[ -z "$INTERVAL" ]]    && INTERVAL=$(config_get_default "spike_detection.histogram_interval_minutes" "30")
[[ -z "$SPLIT_RATIO" ]] && SPLIT_RATIO=$(config_get_default "spike_detection.split_ratio" "0")

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

# --- Read config ---
INVESTIGATION_NAME=$(config_get_default "name" "investigation")
INDEX_PATTERN=$(config_get_default "spike_detection.index_pattern" "logstash-*")
TIMESTAMP_FIELD=$(config_get_default "spike_detection.timestamp_field" "@timestamp")

# Build the ES query from config
SPIKE_QUERY=$(config_build_es_query "spike_detection.query")
if [[ "$SPIKE_QUERY" == "null" || -z "$SPIKE_QUERY" ]]; then
    echo "ERROR: spike_detection.query is missing from config file." >&2
    exit 1
fi

echo "================================================="
echo " Spike detector: ${INVESTIGATION_NAME}"
echo "================================================="
SPLIT_INFO=""
if [[ "$SPLIT_RATIO" != "0" ]]; then
    SPLIT_INFO="  |  split-ratio: ${SPLIT_RATIO}"
fi
echo "  Environment : $ENV  |  ${FROM_TS:+${FROM_TS} -> ${TO_TS}}${FROM_TS:-last ${TIME_RANGE}h}  |  interval: ${INTERVAL}m  |  spike >= ${PERIOD} bucket(s)${SPLIT_INFO}"
if [[ $VERBOSITY -ge 1 ]]; then
    echo "  Kibana URL  : $KIBANA_URL"
    echo "  Index       : $INDEX_PATTERN"
fi
echo "-------------------------------------------------"
echo ""

# --- Build full ES query with time range ---
FULL_QUERY=$(python3 -c "
import json, sys

spike_query = json.loads(sys.argv[1])
time_range_h = sys.argv[2]
timestamp_field = sys.argv[3]
from_ts = sys.argv[4]
to_ts = sys.argv[5]

# Wrap the user query inside a bool.must with the time range filter
if from_ts and to_ts:
    time_filter = {
        'range': {
            timestamp_field: {
                'gte': from_ts,
                'lte': to_ts
            }
        }
    }
else:
    time_filter = {
        'range': {
            timestamp_field: {
                'gte': f'now-{time_range_h}h',
                'lte': 'now'
            }
        }
    }

# If the spike query is already a bool, add to its must array
if 'bool' in spike_query:
    if 'must' not in spike_query['bool']:
        spike_query['bool']['must'] = []
    if isinstance(spike_query['bool']['must'], list):
        spike_query['bool']['must'].append(time_filter)
    else:
        spike_query['bool']['must'] = [spike_query['bool']['must'], time_filter]
else:
    # Wrap in a bool.must
    spike_query = {
        'bool': {
            'must': [spike_query, time_filter]
        }
    }

print(json.dumps(spike_query))
" "$SPIKE_QUERY" "$TIME_RANGE" "$TIMESTAMP_FIELD" "${FROM_TS:-}" "${TO_TS:-}")

# --- Build the full request body ---
REQUEST_BODY=$(python3 -c "
import json, sys

query = json.loads(sys.argv[1])
timestamp_field = sys.argv[2]
interval = sys.argv[3]
time_range_h = sys.argv[4]
index_pattern = sys.argv[5]
from_ts = sys.argv[6]
to_ts = sys.argv[7]

if from_ts and to_ts:
    bounds_min = from_ts
    bounds_max = to_ts
else:
    bounds_min = f'now-{time_range_h}h'
    bounds_max = 'now'

body = {
    'params': {
        'index': index_pattern,
        'body': {
            'size': 0,
            'query': query,
            'aggs': {
                'spikes_over_time': {
                    'date_histogram': {
                        'field': timestamp_field,
                        'fixed_interval': f'{interval}m',
                        'extended_bounds': {
                            'min': bounds_min,
                            'max': bounds_max
                        }
                    }
                }
            }
        }
    }
}

print(json.dumps(body))
" "$FULL_QUERY" "$TIMESTAMP_FIELD" "$INTERVAL" "$TIME_RANGE" "$INDEX_PATTERN" "${FROM_TS:-}" "${TO_TS:-}")

# --- Fetch aggregations from Kibana ---
echo "Fetching data from Kibana..."

RESPONSE=$(curl -sS -k --location \
    --connect-timeout 10 \
    --max-time 120 \
    "${KIBANA_URL}/internal/search/es" \
    --header 'kbn-xsrf: kibana header' \
    --header 'Content-Type: application/json' \
    --header "Authorization: Basic ${BASIC_AUTH}" \
    --data-raw "$REQUEST_BODY")

# --- Validate response ---
if [[ -z "$RESPONSE" ]]; then
    echo "ERROR: Empty response — curl failed to connect to ${KIBANA_URL}" >&2
    echo "       Make sure you are tunneled / on VPN for this environment." >&2
    exit 1
fi

if ! echo "$RESPONSE" | jq -e '.rawResponse' > /dev/null 2>&1; then
    echo "ERROR: Unexpected response from Kibana:" >&2
    echo "$RESPONSE" >&2
    exit 1
fi

TOTAL=$(echo "$RESPONSE" | jq -r '.rawResponse.hits.total | if type == "number" then . else .value end')
TOOK=$(echo "$RESPONSE" | jq -r '.rawResponse.took')
BUCKETS=$(echo "$RESPONSE" | jq -r '.rawResponse.aggregations.spikes_over_time.buckets')
BUCKET_COUNT=$(echo "$BUCKETS" | jq 'length')

echo "Query completed in ${TOOK}ms — ${TOTAL} total matching events across ${BUCKET_COUNT} buckets"
echo ""

if [[ "$TOTAL" == "0" ]]; then
    echo "No matching events found in this time window. All good!"
    exit 0
fi

# --- Spike detection ---
INTERVAL_MS=$(( INTERVAL * 60 * 1000 ))

SPIKE_PERIODS=$(echo "$BUCKETS" | jq -r '.[] | "\(.key) \(.doc_count) \(.key_as_string)"' \
  | awk -v interval_ms="$INTERVAL_MS" -v min_buckets="$PERIOD" -v interval_min="$INTERVAL" -v split_ratio="$SPLIT_RATIO" '
    function emit_spike() {
        if (in_spike && buckets >= min_buckets) {
            duration_s = int((end_key + interval_ms - start_key) / 1000)
            print "SPIKE " start_ts " -> " end_ts "  total=" total "  buckets=" buckets "  interval=" interval_min "m  duration_s=" duration_s
        }
    }
    BEGIN { in_spike=0; start_key=-1; start_ts=""; end_ts=""; end_key=0; total=0; buckets=0; peak=0 }
    {
        key=$1; count=$2; ts=$3

        if (count > 0) {
            if (!in_spike || key - prev_key > interval_ms) {
                # Gap between buckets or first bucket — start new spike
                emit_spike()
                in_spike=1; start_ts=ts; start_key=key; total=0; buckets=0; peak=0
            } else if (split_ratio > 0 && peak > 0 && count < split_ratio * peak) {
                # Count dropped below split_ratio * local peak — close current, start new
                emit_spike()
                in_spike=1; start_ts=ts; start_key=key; total=0; buckets=0; peak=0
            }
            if (count > peak) peak = count
            end_ts=ts; end_key=key; total+=count; buckets++; prev_key=key
        } else {
            emit_spike()
            in_spike=0; buckets=0; total=0; peak=0
        }
    }
    END {
        emit_spike()
    }
')

if [[ $VERBOSITY -ge 1 ]]; then
    echo "Statistics:"
    echo "  Max in any bucket : $(echo "$BUCKETS" | jq '[.[].doc_count] | max')"
    echo "  Min spike period  : ${PERIOD} consecutive ${INTERVAL}m bucket(s) above zero"
    if [[ "$SPLIT_RATIO" != "0" ]]; then
        echo "  Split ratio       : ${SPLIT_RATIO} (split when count < ${SPLIT_RATIO} * peak)"
    fi
    echo ""
fi

if [[ -z "$SPIKE_PERIODS" ]]; then
    echo "No spikes detected — no run of >= ${PERIOD} consecutive non-zero ${INTERVAL}m bucket(s)."
else
    SPIKE_COUNT=$(echo "$SPIKE_PERIODS" | grep -c .)
    echo "SPIKES DETECTED: ${SPIKE_COUNT} period(s) with >= ${PERIOD} consecutive non-zero ${INTERVAL}m bucket(s):"
    echo "------------------------------------------------------------------"
    echo "$SPIKE_PERIODS" | while IFS= read -r line; do
        echo "  !! $line"
    done
fi

if [[ $VERBOSITY -ge 1 ]]; then
    echo ""
    if [[ $VERBOSITY -ge 2 ]]; then
        echo "Full histogram (${INTERVAL}m buckets, last ${TIME_RANGE}h, all buckets):"
        echo "------------------------------------------------------------------"
        echo "$BUCKETS" | jq -r '.[] | "  \(.key_as_string)  count=\(.doc_count)"'
    else
        echo "Full histogram (${INTERVAL}m buckets, last ${TIME_RANGE}h, non-zero only):"
        echo "------------------------------------------------------------------"
        echo "$BUCKETS" | jq -r '.[] | select(.doc_count > 0) | "  \(.key_as_string)  count=\(.doc_count)"'
    fi
fi

echo ""
echo "Done."
