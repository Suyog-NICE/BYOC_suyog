#!/usr/bin/env bash
# sample-requests.sh
# Fetches slow lambda-chat-gateway requests within given time buckets and randomly
# samples N request_uuids for investigation.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./sample-requests.sh <ENV> [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml (e.g. ic-na1-prod, be-eu1-prod)
#                     Run: source kibana-config.sh && echo "${ALL_ENVS[*]}" to list all known keys.
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --from TIMESTAMP  Start of time range, ISO8601 (e.g. 2026-03-02T05:30:00.000Z)
#   --to TIMESTAMP    End of time range, ISO8601 (e.g. 2026-03-02T21:00:00.000Z)
#   --segments N      Number of time segments to divide spike into (default: 10)
#   --count N         Number of random samples to pick per segment (default: 5)
#   --exec-time N     Minimum ctxt_execution_time in ms (default: 10000)
#   -v                Verbose: show timestamp and execution time alongside uuid
#   -vv               Very verbose: show full aggregation JSON
#
# Time range input (if --from/--to not provided):
#   Pipe or pass via stdin — one entry per line, supported formats:
#     "SPIKE 2026-03-02T14:35:00.000Z -> 2026-03-02T14:45:00.000Z  total=11  buckets=3"
#     "2026-03-02T14:35:00.000Z"
#   The script takes min(all starts) as --from and max(all ends) as --to.
#
# Examples:
#   # Explicit range
#   KIBANA_BASIC_AUTH="..." ./sample-requests.sh ic-na1-prod --from 2026-03-02T05:30:00.000Z --to 2026-03-02T21:00:00.000Z
#
#   # Pipe spike periods from identify-spikes.sh
#   KIBANA_BASIC_AUTH="..." ./identify-spikes.sh ic-na1-prod | grep "^  !!" | KIBANA_BASIC_AUTH="..." ./sample-requests.sh ic-na1-prod
#
#   # Pipe with custom segment/sample counts
#   KIBANA_BASIC_AUTH="..." ./identify-spikes.sh ic-na1-prod | grep "^  !!" | KIBANA_BASIC_AUTH="..." ./sample-requests.sh ic-na1-prod --segments 5 --count 2 -v

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=kibana-config.sh
source "${SCRIPT_DIR}/kibana-config.sh"

# --- Dependency checks ---
for cmd in curl jq; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

# --- Argument parsing ---
if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> [--from TS] [--to TS] [--segments N] [--count N] [--exec-time N] [-v|-vv]" >&2
    exit 1
fi

if [[ -z "${KIBANA_BASIC_AUTH:-}" ]]; then
    echo "ERROR: KIBANA_BASIC_AUTH environment variable is not set." >&2
    echo "       Generate it with: echo -n \"user:password\" | base64" >&2
    exit 1
fi

ENV="$1"
shift

FROM=""
TO=""
SEGMENTS=10
COUNT=5
EXEC_TIME=10000
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --from)        FROM="$2";        shift 2 ;;
        --to)          TO="$2";          shift 2 ;;
        --segments)    SEGMENTS="$2";    shift 2 ;;
        --count)       COUNT="$2";       shift 2 ;;
        --exec-time)   EXEC_TIME="$2";   shift 2 ;;
        -vv)           VERBOSITY=2;      shift ;;
        -v)            VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

# --- Resolve time range ---
# If --from/--to not provided, read time buckets/spike periods from stdin
if [[ -z "$FROM" || -z "$TO" ]]; then
    if [[ -t 0 ]]; then
        echo "ERROR: No --from/--to provided and stdin is a terminal. Pipe spike output or provide --from/--to." >&2
        exit 1
    fi

    ALL_TIMESTAMPS=()
    SPIKE_INTERVAL_MIN=0
    while IFS= read -r line; do
        # Strip leading whitespace and "!! " prefix (from identify-spikes.sh output)
        line=$(echo "$line" | sed 's/^[[:space:]]*//' | sed 's/^!! //' | sed 's/^SPIKE //')

        # Parse bucket interval if present: "interval=5m"
        if [[ "$line" =~ interval=([0-9]+)m ]]; then
            SPIKE_INTERVAL_MIN="${BASH_REMATCH[1]}"
        fi

        # Format: "2026-03-02T14:35:00.000Z -> 2026-03-02T14:45:00.000Z  total=..."
        if [[ "$line" =~ ([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z)[[:space:]]*-\>[[:space:]]*([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z) ]]; then
            ALL_TIMESTAMPS+=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}")
        # Format: bare timestamp "2026-03-02T14:35:00.000Z"
        elif [[ "$line" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z) ]]; then
            ALL_TIMESTAMPS+=("${BASH_REMATCH[1]}")
        fi
    done

    if [[ ${#ALL_TIMESTAMPS[@]} -eq 0 ]]; then
        echo "ERROR: No valid timestamps found in stdin input." >&2
        exit 1
    fi

    # Sort and pick min/max
    SORTED=$(printf '%s\n' "${ALL_TIMESTAMPS[@]}" | sort)
    FROM=$(echo "$SORTED" | head -n1)
    TO=$(echo "$SORTED" | tail -n1)

    # end_ts in spike output is the START of the last bucket, not its end.
    # Extend TO by one bucket interval so the full last bucket is included.
    # This fixes the case where FROM=TO (single-bucket spike), which would
    # otherwise make the ES query match nothing.
    if [[ "$SPIKE_INTERVAL_MIN" -gt 0 ]]; then
        TO_EPOCH_TMP=$(date -d "$TO" +%s%3N 2>/dev/null || \
            python3 -c "from datetime import datetime,timezone; s='$TO'.replace('Z','+00:00'); print(int(datetime.fromisoformat(s).timestamp()*1000))")
        TO_EPOCH_TMP=$(( TO_EPOCH_TMP + SPIKE_INTERVAL_MIN * 60 * 1000 ))
        TO=$(date -d "@$(( TO_EPOCH_TMP / 1000 ))" -u +'%Y-%m-%dT%H:%M:%S.000Z' 2>/dev/null || \
            python3 -c "from datetime import datetime,timezone; print(datetime.fromtimestamp($TO_EPOCH_TMP/1000,tz=timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.000Z'))")
    fi
fi

echo "================================================="
echo " Slow request sampler"
echo "================================================="
echo "  Environment : $ENV  |  from: $FROM  |  to: $TO"
echo "  Sampling    : $SEGMENTS segments x $COUNT samples  |  exec_time > ${EXEC_TIME}ms"
if [[ $VERBOSITY -ge 1 ]]; then
    echo "  Kibana URL  : $KIBANA_URL"
fi
echo "-------------------------------------------------"
echo ""

# --- Calculate per-segment interval ---
# Divide the full time range into SEGMENTS equal segments.
# ES date_histogram will create one bucket per segment; top_hits fetches
# COUNT docs per bucket and Fisher-Yates picks them all (random within the pool ES returns).
# This approach scales to any dataset size — no pagination needed.
FROM_EPOCH=$(date -d "$FROM" +%s%3N 2>/dev/null || python3 -c "
from datetime import datetime, timezone
s='$FROM'.replace('Z','+00:00')
print(int(datetime.fromisoformat(s).timestamp()*1000))")
TO_EPOCH=$(date -d "$TO" +%s%3N 2>/dev/null || python3 -c "
from datetime import datetime, timezone
s='$TO'.replace('Z','+00:00')
print(int(datetime.fromisoformat(s).timestamp()*1000))")

RANGE_MS=$(( TO_EPOCH - FROM_EPOCH ))
INTERVAL_MS=$(( RANGE_MS / SEGMENTS ))

if [[ "$INTERVAL_MS" -lt 60000 ]]; then
    INTERVAL_MS=60000  # minimum 1 minute
fi

# --- Fetch via date histogram + top_hits aggregation ---
echo "Fetching requests from Kibana (${SEGMENTS} segments of ~$(( INTERVAL_MS / 60000 ))m each, ${COUNT} sample(s)/segment)..."

RESPONSE=$(curl -sS -k --location \
    --connect-timeout 10 \
    --max-time 120 \
    "${KIBANA_URL}/internal/search/es" \
    --header 'kbn-xsrf: kibana header' \
    --header 'Content-Type: application/json' \
    --header "Authorization: Basic ${BASIC_AUTH}" \
    --data-raw "{
      \"params\": {
        \"index\": \"logstash-*\",
        \"body\": {
          \"size\": 0,
          \"query\": {
            \"bool\": {
              \"must\": [
                {
                  \"bool\": {
                    \"should\": [
                      { \"match_phrase\": { \"message\": \"Response 200\" } },
                      { \"match_phrase\": { \"message\": \"Response 201\" } }
                    ],
                    \"minimum_should_match\": 1
                  }
                },
                { \"term\": { \"ctxt_immediate_service_identifier\": \"dfo-chat-integration\" } },
                { \"range\": { \"ctxt_execution_time\": { \"gt\": ${EXEC_TIME} } } },
                {
                  \"range\": {
                    \"@timestamp\": {
                      \"gte\": \"${FROM}\",
                      \"lte\": \"${TO}\"
                    }
                  }
                }
              ],
              \"must_not\": [
                { \"match_phrase\": { \"message\": \"Guzzle\" } }
              ]
            }
          },
          \"aggs\": {
            \"time_segments\": {
              \"date_histogram\": {
                \"field\": \"@timestamp\",
                \"fixed_interval\": \"${INTERVAL_MS}ms\",
                \"extended_bounds\": { \"min\": \"${FROM}\", \"max\": \"${TO}\" }
              },
              \"aggs\": {
                \"samples\": {
                  \"top_hits\": {
                    \"size\": ${COUNT},
                    \"_source\": [\"request_uuid\", \"@timestamp\", \"ctxt_execution_time\"]
                  }
                }
              }
            }
          }
        }
      }
    }")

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
NON_EMPTY_BUCKETS=$(echo "$RESPONSE" | jq '[.rawResponse.aggregations.time_segments.buckets[] | select(.doc_count > 0)] | length')

echo "Query completed in ${TOOK}ms — ${TOTAL} total matches across ${NON_EMPTY_BUCKETS} non-empty segment(s)"
echo ""

if [[ "$TOTAL" == "0" ]]; then
    echo "No slow requests found in the given time range."
    exit 0
fi

if [[ $VERBOSITY -ge 2 ]]; then
    echo "Raw aggregation buckets:"
    echo "$RESPONSE" | jq '.rawResponse.aggregations.time_segments.buckets'
    echo ""
fi

# --- Pick COUNT random candidates per non-empty segment (without replacement) ---
# jq lacks true rand — iterate buckets in bash, pick random indices per bucket
SAMPLED=()
while IFS= read -r bucket; do
    hits_count=$(echo "$bucket" | jq '.samples.hits.hits | length')
    if [[ "$hits_count" -gt 0 ]]; then
        pick_count=$(( COUNT < hits_count ? COUNT : hits_count ))
        # Fisher-Yates sample: build available index list, pick pick_count without replacement
        AVAILABLE=()
        for (( i=0; i<hits_count; i++ )); do AVAILABLE+=("$i"); done
        for (( k=0; k<pick_count; k++ )); do
            r=$(( RANDOM % ${#AVAILABLE[@]} ))
            idx="${AVAILABLE[$r]}"
            AVAILABLE=("${AVAILABLE[@]:0:$r}" "${AVAILABLE[@]:$((r+1))}")
            if [[ $VERBOSITY -ge 1 ]]; then
                line=$(echo "$bucket" | jq -r --argjson idx "$idx" '.samples.hits.hits[$idx]._source | "\(.request_uuid)  \(.["@timestamp"])  exec_time=\(.ctxt_execution_time)ms"')
            else
                line=$(echo "$bucket" | jq -r --argjson idx "$idx" '.samples.hits.hits[$idx]._source.request_uuid')
            fi
            SAMPLED+=("$line")
        done
    fi
done < <(echo "$RESPONSE" | jq -c '.rawResponse.aggregations.time_segments.buckets[] | select(.doc_count > 0)')

MAX_SAMPLES=$(( SEGMENTS * COUNT ))
if [[ "${#SAMPLED[@]}" -gt "$MAX_SAMPLES" ]]; then
    SAMPLED=("${SAMPLED[@]:0:$MAX_SAMPLES}")
fi

ACTUAL_COUNT="${#SAMPLED[@]}"

if [[ $VERBOSITY -ge 1 ]]; then
    echo "Sampled ${ACTUAL_COUNT} request(s) — up to ${COUNT} random per segment across ${SEGMENTS} segments:"
    echo "------------------------------------------------------------------"
else
    echo "Sampled ${ACTUAL_COUNT} request_uuid(s) — up to ${COUNT} per segment:"
    echo "------------------------------------------------------------------"
fi

for line in "${SAMPLED[@]}"; do
    echo "  $line"
done

echo ""
echo "Done."
