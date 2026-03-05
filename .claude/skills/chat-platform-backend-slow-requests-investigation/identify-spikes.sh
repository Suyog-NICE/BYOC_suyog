#!/usr/bin/env bash
# identify-spikes.sh
# Identifies spikes in slow lambda-chat-gateway backend API requests over the last 24h.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./identify-spikes.sh <ENV> [OPTIONS]
#
# Arguments:
#   ENV           Environment key from developers-manifest environments.yml (e.g. ic-na1-prod, be-eu1-prod)
#                 Run: source kibana-config.sh && echo "${ALL_ENVS[*]}" to list all known keys.
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#                       Generate with: echo -n "user:password" | base64
#
# Options:
#   --period N        Minimum number of consecutive buckets with slow requests to flag as a spike (default: 1)
#   --time-range N    Look back N hours (default: 24)
#   --exec-time N     Minimum ctxt_execution_time in ms to consider slow (default: 10000)
#   --interval N      Histogram bucket interval in minutes (default: 30)
#   -v                Verbose: also print statistics and full non-zero histogram
#   -vv               Very verbose: print statistics, full histogram including zero buckets
#
# Examples:
#   KIBANA_BASIC_AUTH="dXNlcjpwYXNzd29yZA==" ./identify-spikes.sh ic-na1-prod
#   KIBANA_BASIC_AUTH="dXNlcjpwYXNzd29yZA==" ./identify-spikes.sh ic-eu1-prod --period 2 --interval 30 --time-range 48 -v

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
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> [--period N] [--time-range N] [--exec-time N] [--interval N] [-v|-vv]" >&2
    exit 1
fi

if [[ -z "${KIBANA_BASIC_AUTH:-}" ]]; then
    echo "ERROR: KIBANA_BASIC_AUTH environment variable is not set." >&2
    echo "       Generate it with: echo -n \"user:password\" | base64" >&2
    exit 1
fi

ENV="$1"
BASIC_AUTH="$KIBANA_BASIC_AUTH"
shift 1

PERIOD=1            # minimum consecutive buckets with slow requests to call it a spike
TIME_RANGE=24
EXEC_TIME=10000
INTERVAL=30
VERBOSITY=0         # 0=minimal, 1=verbose (-v), 2=very verbose (-vv)

while [[ $# -gt 0 ]]; do
    case "$1" in
        --period)     PERIOD="$2";     shift 2 ;;
        --time-range) TIME_RANGE="$2"; shift 2 ;;
        --exec-time)  EXEC_TIME="$2";  shift 2 ;;
        --interval)   INTERVAL="$2";   shift 2 ;;
        -vv)          VERBOSITY=2;     shift ;;
        -v)           VERBOSITY=1;     shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

KIBANA_URL=$(get_kibana_url "$ENV")

echo "================================================="
echo " Slow lambda-chat-gateway request spike detector"
echo "================================================="
echo "  Environment : $ENV  |  last ${TIME_RANGE}h  |  exec_time > ${EXEC_TIME}ms  |  interval: ${INTERVAL}m  |  spike >= ${PERIOD} bucket(s)"
if [[ $VERBOSITY -ge 1 ]]; then
    echo "  Kibana URL  : $KIBANA_URL"
    echo "  Interval    : ${INTERVAL}m buckets"
fi
echo "-------------------------------------------------"
echo ""

# --- Fetch aggregations from Kibana ---
echo "Fetching data from Kibana..."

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
                      \"gte\": \"now-${TIME_RANGE}h\",
                      \"lte\": \"now\"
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
            \"spikes_over_time\": {
              \"date_histogram\": {
                \"field\": \"@timestamp\",
                \"fixed_interval\": \"${INTERVAL}m\",
                \"extended_bounds\": {
                  \"min\": \"now-${TIME_RANGE}h\",
                  \"max\": \"now\"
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
BUCKETS=$(echo "$RESPONSE" | jq -r '.rawResponse.aggregations.spikes_over_time.buckets')
BUCKET_COUNT=$(echo "$BUCKETS" | jq 'length')

echo "Query completed in ${TOOK}ms — ${TOTAL} total slow requests across ${BUCKET_COUNT} buckets"
echo ""

if [[ "$TOTAL" == "0" ]]; then
    echo "No slow requests found in this time window. All good!"
    exit 0
fi

# --- Spike detection ---
# A spike = PERIOD or more consecutive buckets with doc_count > 0.
# Consecutive buckets are those whose keys differ by exactly INTERVAL minutes.

INTERVAL_MS=$(( INTERVAL * 60 * 1000 ))

# Build spike periods using awk:
#   - group consecutive non-zero buckets (gap <= INTERVAL_MS between keys)
#   - emit each group with start time, end time, total count, bucket count
SPIKE_PERIODS=$(echo "$BUCKETS" | jq -r '.[] | "\(.key) \(.doc_count) \(.key_as_string)"' \
  | awk -v interval_ms="$INTERVAL_MS" -v min_buckets="$PERIOD" -v interval_min="$INTERVAL" '
    BEGIN { in_spike=0; start_key=-1; start_ts=""; end_ts=""; end_key=0; total=0; buckets=0 }
    {
        key=$1; count=$2; ts=$3

        if (count > 0) {
            if (!in_spike || key - prev_key > interval_ms) {
                # flush previous spike if it qualified
                if (in_spike && buckets >= min_buckets) {
                    print "SPIKE " start_ts " -> " end_ts "  total=" total "  buckets=" buckets "  interval=" interval_min "m"
                }
                # start new spike
                in_spike=1; start_ts=ts; total=0; buckets=0
            }
            end_ts=ts; end_key=key; total+=count; buckets++; prev_key=key
        } else {
            if (in_spike && buckets >= min_buckets) {
                print "SPIKE " start_ts " -> " end_ts "  total=" total "  buckets=" buckets "  interval=" interval_min "m"
            }
            in_spike=0; buckets=0; total=0
        }
    }
    END {
        if (in_spike && buckets >= min_buckets) {
            print "SPIKE " start_ts " -> " end_ts "  total=" total "  buckets=" buckets "  interval=" interval_min "m"
        }
    }
')

if [[ $VERBOSITY -ge 1 ]]; then
    echo "Statistics:"
    echo "  Max in any bucket : $(echo "$BUCKETS" | jq '[.[].doc_count] | max')"
    echo "  Min spike period  : ${PERIOD} consecutive ${INTERVAL}m bucket(s) above zero"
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
