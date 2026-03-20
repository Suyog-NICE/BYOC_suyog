#!/usr/bin/env bash
# direct-investigate.sh
# Directly investigate known correlation values (trace IDs, request UUIDs, etc.)
# without running spike detection. Fetches related logs and writes per-value JSON files.
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./direct-investigate.sh <ENV> --config <path> --values VAL,... [OPTIONS]
#
# Arguments:
#   ENV               Environment key from developers-manifest environments.yml
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --config PATH      Path to investigation config YAML (required)
#   --values VAL,...   Comma-separated correlation values to investigate (required unless piped)
#   --output-dir DIR   Output directory (default: investigation-direct-YYYYMMDD-HHMMSS)
#   --size N           Max log entries per value (default: from config or 500)
#   --time-range N     Look back N hours (default: from config or 168)
#   -v                 Verbose
#   -vv                Very verbose
#
# Input (if --values not provided):
#   Read correlation values from stdin, one per line.
#
# Examples:
#   # Investigate specific trace IDs
#   KIBANA_BASIC_AUTH="..." ./direct-investigate.sh ic-na1-prod \
#     --config investigations/error-spikes.yml \
#     --values "abc123-trace-id,def456-trace-id"
#
#   # Pipe values from a file
#   cat trace-ids.txt | KIBANA_BASIC_AUTH="..." ./direct-investigate.sh ic-na1-prod \
#     --config investigations/error-spikes.yml --output-dir ./my-investigation
#
#   # Investigate a single request UUID
#   KIBANA_BASIC_AUTH="..." ./direct-investigate.sh ic-eu1-prod \
#     --config investigations/slow-chat-requests.yml \
#     --values "6b1e0c86-6cec-4adf-92cd-d6f92a4ca2f5"

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

if [[ $# -lt 1 ]]; then
    echo "Usage: KIBANA_BASIC_AUTH=\"<base64>\" $0 <ENV> --config <path> --values VAL,... [--output-dir DIR] [--size N] [--time-range N] [-v|-vv]" >&2
    exit 1
fi

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

ENV="$1"
shift

CONFIG_FILE="${CONFIG_FILE:-}"
VALUES_RAW=""
OUTPUT_DIR="investigation-direct-$(date +%Y%m%d-%H%M%S)"
SIZE=""
TIME_RANGE=""
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)      CONFIG_FILE="$2"; shift 2 ;;
        --values)      VALUES_RAW="$2";  shift 2 ;;
        --output-dir)  OUTPUT_DIR="$2";  shift 2 ;;
        --size)        SIZE="$2";        shift 2 ;;
        --time-range)  TIME_RANGE="$2";  shift 2 ;;
        -vv)           VERBOSITY=2;      shift ;;
        -v)            VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }
[[ -z "$SIZE" ]]        && SIZE=$(config_get_default "direct_investigation.max_per_group" "500")
[[ -z "$TIME_RANGE" ]]  && TIME_RANGE=$(config_get_default "direct_investigation.time_range_hours" "168")

# Read config
INVESTIGATION_NAME=$(config_get_default "name" "investigation")
CORRELATION_FIELD=$(config_get_default "direct_investigation.correlation_field" "request_uuid")

# Collect values
if [[ -n "$VALUES_RAW" ]]; then
    mapfile -t VALUES < <(echo "$VALUES_RAW" | tr ',; ' '\n' | grep -v '^$')
elif [[ ! -t 0 ]]; then
    mapfile -t VALUES < <(
        while IFS= read -r line; do
            echo "$line" | awk '{print $1}' | grep -v '^$'
        done | grep -v '^$'
    )
else
    echo "ERROR: No --values provided and stdin is a terminal." >&2
    exit 1
fi

if [[ "${#VALUES[@]}" -eq 0 ]]; then
    echo "ERROR: No correlation values provided." >&2
    exit 1
fi

# Deduplicate
mapfile -t VALUES < <(printf '%s\n' "${VALUES[@]}" | sort -u)

mkdir -p "$OUTPUT_DIR"
cp "$CONFIG_FILE" "${OUTPUT_DIR}/config.yml"

VERB_FLAG=""
[[ $VERBOSITY -eq 1 ]] && VERB_FLAG="-v"
[[ $VERBOSITY -ge 2 ]] && VERB_FLAG="-vv"

echo "================================================="
echo " Direct investigation: ${INVESTIGATION_NAME}"
echo "================================================="
echo "  Environment  : $ENV"
echo "  Correlation  : $CORRELATION_FIELD"
echo "  Values       : ${#VALUES[@]}"
echo "  Time range   : last ${TIME_RANGE}h"
echo "  Output dir   : $OUTPUT_DIR"
echo "-------------------------------------------------"
echo ""

# Fetch related logs
printf '%s\n' "${VALUES[@]}" | \
    KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
    "${SCRIPT_DIR}/fetch-related-logs.sh" "$ENV" \
    --config "$CONFIG_FILE" \
    --size "$SIZE" \
    --time-range "$TIME_RANGE" \
    --output-dir "$OUTPUT_DIR" \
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
echo "  Files written : $FILE_COUNT"
echo "  Total entries : $ENTRY_COUNT"
echo "  Output dir    : $OUTPUT_DIR"
echo "================================================="
