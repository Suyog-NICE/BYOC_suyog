#!/usr/bin/env bash
# investigate-requests.sh
# Fetches all log messages for given request_uuids in parallel, one file per UUID.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./investigate-requests.sh <ENV> [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml (e.g. ic-na1-prod, be-eu1-prod)
#                     Run: source kibana-config.sh && echo "${ALL_ENVS[*]}" to list all known keys.
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --uuids UUID,...    Comma-separated list of request_uuids to investigate
#   --size N            Max log entries per request (default: 500)
#   --output-dir DIR    Directory to write per-UUID JSON files (required)
#   -v                  Verbose: print progress and summary to stderr
#   -vv                 Very verbose: also print raw ES response per UUID to stderr
#
# Input (if --uuids not provided):
#   Read request_uuids from stdin, one per line.
#   Supports plain uuids or verbose output from sample-requests.sh:
#     "6b1e0c86-6cec-4adf-92cd-d6f92a4ca2f5"
#     "6b1e0c86-6cec-4adf-92cd-d6f92a4ca2f5  2026-03-02T18:27:23.890Z  exec_time=15234ms"
#
# Output:
#   One file per UUID written to <output-dir>/<uuid>.json
#   Each file is a JSON array of log entries sorted by timestamp asc:
#   [ { "timestamp": "...", "message": "..." }, ... ]
#
# Examples:
#   # Pipe from sample-requests.sh
#   KIBANA_BASIC_AUTH="..." ./sample-requests.sh ic-na1-prod --from ... --to ... \
#     | KIBANA_BASIC_AUTH="..." ./investigate-requests.sh ic-na1-prod --output-dir ./findings
#
#   # Explicit UUIDs
#   KIBANA_BASIC_AUTH="..." ./investigate-requests.sh ic-na1-prod \
#     --uuids "6b1e0c86-...,9b4bb2f0-..." --output-dir ./findings
#
#   # Full pipeline
#   KIBANA_BASIC_AUTH="..." ./identify-spikes.sh ic-na1-prod \
#     | grep "^  !!" \
#     | KIBANA_BASIC_AUTH="..." ./sample-requests.sh ic-na1-prod \
#     | KIBANA_BASIC_AUTH="..." ./investigate-requests.sh ic-na1-prod --output-dir ./findings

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
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> [--uuids UUID,...] [--size N] --output-dir DIR [-v|-vv]" >&2
    exit 1
fi

if [[ -z "${KIBANA_BASIC_AUTH:-}" ]]; then
    echo "ERROR: KIBANA_BASIC_AUTH environment variable is not set." >&2
    echo "       Generate it with: echo -n \"user:password\" | base64" >&2
    exit 1
fi

ENV="$1"
shift

UUIDS_RAW=""
SIZE=500
OUTPUT_DIR=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uuids)       UUIDS_RAW="$2";   shift 2 ;;
        --size)        SIZE="$2";         shift 2 ;;
        --output-dir)  OUTPUT_DIR="$2";   shift 2 ;;
        -vv)           VERBOSITY=2;       shift ;;
        -v)            VERBOSITY=1;       shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

if [[ -z "$OUTPUT_DIR" ]]; then
    echo "ERROR: --output-dir is required." >&2
    exit 1
fi

KIBANA_URL=$(get_kibana_url "$ENV")
BASIC_AUTH="$KIBANA_BASIC_AUTH"

# --- Collect UUIDs ---
if [[ -n "$UUIDS_RAW" ]]; then
    mapfile -t UUIDS < <(echo "$UUIDS_RAW" | tr ',; ' '\n' | grep -E '^[0-9a-f-]{36}$')
else
    if [[ -t 0 ]]; then
        echo "ERROR: No --uuids provided and stdin is a terminal. Pipe UUIDs or use --uuids." >&2
        exit 1
    fi
    mapfile -t UUIDS < <(
        while IFS= read -r line; do
            echo "$line" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | head -n1
        done | grep -v '^$'
    )
fi

if [[ "${#UUIDS[@]}" -eq 0 ]]; then
    echo "ERROR: No valid request_uuids found in input." >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

if [[ $VERBOSITY -ge 1 ]]; then
    echo "=================================================" >&2
    echo " Request investigator" >&2
    echo "=================================================" >&2
    echo "  Environment : $ENV" >&2
    echo "  Kibana URL  : $KIBANA_URL" >&2
    echo "  UUIDs       : ${#UUIDS[@]}" >&2
    echo "  Max size    : $SIZE per request" >&2
    echo "  Output dir  : $OUTPUT_DIR" >&2
    echo "-------------------------------------------------" >&2
    echo "" >&2
    echo "Fetching logs for ${#UUIDS[@]} request(s) in parallel..." >&2
fi

# --- Per-UUID fetch function (runs in background) ---
fetch_one() {
    local uuid="$1"
    local out_file="${OUTPUT_DIR}/${uuid}.json"

    local response
    response=$(curl -sS -k --location \
        --connect-timeout 10 \
        --max-time 60 \
        "${KIBANA_URL}/internal/search/es" \
        --header 'kbn-xsrf: kibana header' \
        --header 'Content-Type: application/json' \
        --header "Authorization: Basic ${BASIC_AUTH}" \
        --data-raw "{
          \"params\": {
            \"index\": \"logstash-*\",
            \"body\": {
              \"size\": ${SIZE},
              \"_source\": [\"@timestamp\", \"message\", \"request_uuid\"],
              \"query\": {
                \"bool\": {
                  \"must\": [
                    { \"term\": { \"request_uuid\": \"${uuid}\" } },
                    { \"range\": { \"@timestamp\": { \"gte\": \"now-7d\" } } }
                  ]
                }
              },
              \"sort\": [{ \"@timestamp\": { \"order\": \"asc\" } }]
            }
          }
        }")

    if [[ -z "$response" ]]; then
        echo "ERROR [$uuid]: Empty response — curl failed" >&2
        return 1
    fi

    if ! echo "$response" | jq -e '.rawResponse' > /dev/null 2>&1; then
        echo "ERROR [$uuid]: Unexpected response: $response" >&2
        return 1
    fi

    if [[ $VERBOSITY -ge 2 ]]; then
        echo "Raw response for $uuid:" >&2
        echo "$response" | jq '.rawResponse' >&2
        echo "" >&2
    fi

    local fetched
    fetched=$(echo "$response" | jq '.rawResponse.hits.hits | length')

    if [[ "$fetched" == "0" ]]; then
        if [[ $VERBOSITY -ge 1 ]]; then echo "  [$uuid] no log entries found" >&2; fi
        echo "[]" > "$out_file"
        return 0
    fi

    echo "$response" | jq '
        [.rawResponse.hits.hits[]._source]
        | sort_by(.["@timestamp"])
        | map({ timestamp: .["@timestamp"], message: .message })
    ' > "$out_file"

    if [[ $VERBOSITY -ge 1 ]]; then echo "  [$uuid] ${fetched} entries → $(basename "$out_file")" >&2; fi
}

# Export variables and function so subshells can access them
export KIBANA_URL BASIC_AUTH SIZE OUTPUT_DIR VERBOSITY
export -f fetch_one

# --- Launch all fetches in parallel ---
PIDS=()
for uuid in "${UUIDS[@]}"; do
    fetch_one "$uuid" &
    PIDS+=($!)
done

# --- Wait and collect failures ---
FAILED=0
for pid in "${PIDS[@]}"; do
    if ! wait "$pid"; then
        FAILED=$(( FAILED + 1 ))
    fi
done

# --- Summary ---
FILE_COUNT=$(find "$OUTPUT_DIR" -maxdepth 1 -name "*.json" | wc -l | tr -d ' ')
ENTRY_COUNT=0
if [[ "$FILE_COUNT" -gt 0 ]]; then
    ENTRY_COUNT=$(jq -s '[.[] | length] | add // 0' "${OUTPUT_DIR}"/*.json 2>/dev/null || echo "?")
fi

if [[ $VERBOSITY -ge 1 ]]; then
    echo "" >&2
    echo "Done: ${FILE_COUNT} file(s) written, ${ENTRY_COUNT} total log entries" >&2
    if [[ "$FAILED" -gt 0 ]]; then
        echo "WARNING: ${FAILED} request(s) failed to fetch" >&2
    fi
fi

if [[ "$FAILED" -gt 0 ]]; then
    exit 1
fi
