#!/usr/bin/env bash
# investigate-all-envs.sh
# Runs the full spike investigation pipeline across all (or selected) environments in parallel:
#   identify-spikes → sample-requests → investigate-requests → <env>.json
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./investigate-all-envs.sh [OPTIONS]
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --envs ENV,...    Comma-separated list of environment keys to check (default: all)
#                     Keys come from developers-manifest environments.yml (e.g. ic-na1-prod,ic-eu1-prod)
#   --output-dir DIR  Directory for output files (default: investigation-YYYYMMDD-HHMMSS)
#   --period N        Min consecutive buckets to flag as spike (default: 1)
#   --time-range N    Look back N hours (default: 24)
#   --exec-time N     Min execution time in ms (default: 10000)
#   --interval N      Histogram bucket interval in minutes (default: 30)
#   --segments N      Number of time segments per spike (default: 10)
#   --count N         Number of random samples to pick per segment (default: 5)
#   --size N          Max log entries to fetch per request investigation (default: 500)
#   --no-parallel     Run environments sequentially instead of in parallel
#   -v                Verbose per-environment progress
#   -vv               Very verbose
#
# Examples:
#   KIBANA_BASIC_AUTH="..." ./investigate-all-envs.sh
#   KIBANA_BASIC_AUTH="..." ./investigate-all-envs.sh --envs ic-na1-prod,ic-eu1-prod --time-range 48 -v
#   KIBANA_BASIC_AUTH="..." ./investigate-all-envs.sh --output-dir ./my-investigation --count 5

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=kibana-config.sh
source "${SCRIPT_DIR}/kibana-config.sh"

# --- Dependency checks ---
for cmd in curl jq; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

# --- Argument parsing ---
if [[ -z "${KIBANA_BASIC_AUTH:-}" ]]; then
    echo "ERROR: KIBANA_BASIC_AUTH environment variable is not set." >&2
    echo "       Generate it with: echo -n \"user:password\" | base64" >&2
    exit 1
fi

ENVS_RAW=""
OUTPUT_DIR="investigation-$(date +%Y%m%d-%H%M%S)"
PERIOD=1
TIME_RANGE=24
EXEC_TIME=10000
INTERVAL=30
SEGMENTS=10
COUNT=5
SIZE=500
PARALLEL=true
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --envs)        ENVS_RAW="$2";    shift 2 ;;
        --output-dir)  OUTPUT_DIR="$2";  shift 2 ;;
        --period)      PERIOD="$2";      shift 2 ;;
        --time-range)  TIME_RANGE="$2";  shift 2 ;;
        --exec-time)   EXEC_TIME="$2";   shift 2 ;;
        --interval)    INTERVAL="$2";    shift 2 ;;
        --segments)    SEGMENTS="$2";    shift 2 ;;
        --count)       COUNT="$2";       shift 2 ;;
        --size)        SIZE="$2";        shift 2 ;;
        --no-parallel) PARALLEL=false;   shift ;;
        -vv)           VERBOSITY=2;      shift ;;
        -v)            VERBOSITY=1;      shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

# Resolve env list
if [[ -n "$ENVS_RAW" ]]; then
    mapfile -t ENVS < <(echo "$ENVS_RAW" | tr ',' '\n' | tr -d ' ' | grep -v '^$')
else
    ENVS=("${ALL_ENVS[@]}")
fi

# Validate all requested envs exist before starting any work
INVALID_ENVS=()
for env in "${ENVS[@]}"; do
    if [[ -z "${_KIBANA_URL_MAP[$env]:-}" ]]; then
        INVALID_ENVS+=("$env")
    fi
done
if [[ ${#INVALID_ENVS[@]} -gt 0 ]]; then
    echo "ERROR: Unknown environment key(s): ${INVALID_ENVS[*]}" >&2
    echo "       Available environments (from developers-manifest environments.yml):" >&2
    for k in $(printf '%s\n' "${!_KIBANA_URL_MAP[@]}" | sort); do
        printf "         %-25s  %s\n" "$k" "${_KIBANA_NAME_MAP[$k]:-}" >&2
    done
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

echo "================================================="
echo " Multi-environment spike investigation"
echo "================================================="
echo "  Environments  : ${#ENVS[@]} (${ENVS[*]})"
echo "  Output dir    : $OUTPUT_DIR"
echo "  Time range    : last ${TIME_RANGE}h  |  exec_time > ${EXEC_TIME}ms"
echo "  Spike period  : >= ${PERIOD} consecutive ${INTERVAL}m bucket(s)"
echo "  Sample        : ${SEGMENTS} segments x ${COUNT} samples"
echo "  Parallel      : $PARALLEL"
echo "-------------------------------------------------"
echo ""

# --- Per-environment pipeline ---
# Each env writes:
#   <output_dir>/<ENV>/            — one <uuid>.json per sampled request (if spikes found)
#   <output_dir>/<ENV>.log         — pipeline stdout/stderr log
#   <output_dir>/<ENV>.status      — "ok_spikes" | "ok_no_spikes" | "error" | "no_requests"
#   <output_dir>/<ENV>.summary     — one-line human summary

run_env() {
    local env="$1"
    local log_file="${OUTPUT_DIR}/${env}.log"
    local status_file="${OUTPUT_DIR}/${env}.status"
    local out_dir="${OUTPUT_DIR}/${env}"
    SPIKE_LINES=""  # initialised here so it is always set when writing the summary

    {
        echo "[$(date -u +%H:%M:%SZ)] Starting $env"

        # Build verbosity flag once, used by all child scripts
        VERB_FLAG=""
        [[ $VERBOSITY -eq 1 ]] && VERB_FLAG="-v"
        [[ $VERBOSITY -ge 2 ]] && VERB_FLAG="-vv"

        # Step 1: identify spikes
        SPIKE_OUTPUT=$(KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
            "${SCRIPT_DIR}/identify-spikes.sh" "$env" \
            --period "$PERIOD" \
            --time-range "$TIME_RANGE" \
            --exec-time "$EXEC_TIME" \
            --interval "$INTERVAL" \
            ${VERB_FLAG:+"$VERB_FLAG"} \
            2>&1) || {
            echo "[$(date -u +%H:%M:%SZ)] ERROR: identify-spikes failed for $env"
            echo "$SPIKE_OUTPUT"
            echo "error" > "$status_file"
            return
        }

        SPIKE_LINES=$(echo "$SPIKE_OUTPUT" | grep "^  !!" || true)

        if [[ -z "$SPIKE_LINES" ]]; then
            echo "[$(date -u +%H:%M:%SZ)] No spikes found in $env"
            echo "ok_no_spikes" > "$status_file"
            return
        fi

        SPIKE_COUNT=$(echo "$SPIKE_LINES" | wc -l | tr -d ' ')
        echo "[$(date -u +%H:%M:%SZ)] $env — found $SPIKE_COUNT spike period(s)"

        # Step 2: sample requests from each spike window independently
        # Each spike is sampled on its own so quiet time between spikes
        # cannot dilute the bucket distribution.
        # We request COUNT from every spike so that sparse spikes (few actual
        # requests) do not cause us to under-sample rich spikes — the final
        # sort-u | head -n COUNT cap ensures we never exceed the limit.
        ALL_UUIDS=""

        while IFS= read -r spike_line; do
            SAMPLE_OUTPUT=$(echo "$spike_line" | \
                KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
                "${SCRIPT_DIR}/sample-requests.sh" "$env" \
                --segments "$SEGMENTS" \
                --count "$COUNT" \
                --exec-time "$EXEC_TIME" \
                ${VERB_FLAG:+"$VERB_FLAG"} \
                2>&1) || {
                echo "[$(date -u +%H:%M:%SZ)] WARN: sample-requests failed for a spike in $env — skipping"
                echo "$SAMPLE_OUTPUT"
                continue
            }
            ALL_UUIDS+="$(echo "$SAMPLE_OUTPUT" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' || true)"$'\n'
        done <<< "$SPIKE_LINES"

        UUIDS=$(echo "$ALL_UUIDS" | grep -E '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | sort -u | head -n "$((SEGMENTS * COUNT))" || true)

        if [[ -z "$UUIDS" ]]; then
            echo "[$(date -u +%H:%M:%SZ)] No request UUIDs sampled for $env"
            echo "no_requests" > "$status_file"
            return
        fi

        UUID_COUNT=$(echo "$UUIDS" | wc -l | tr -d ' ')
        echo "[$(date -u +%H:%M:%SZ)] $env — sampled $UUID_COUNT request UUID(s)"

        # Step 3: investigate sampled requests
        echo "$UUIDS" | \
            KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
            "${SCRIPT_DIR}/investigate-requests.sh" "$env" \
            --size "$SIZE" \
            --output-dir "$out_dir" \
            ${VERB_FLAG:+"$VERB_FLAG"} \
            2>&1 || {
            echo "[$(date -u +%H:%M:%SZ)] ERROR: investigate-requests failed for $env"
            echo "error" > "$status_file"
            return
        }

        REQ_COUNT=$(find "$out_dir" -maxdepth 1 -name "*.json" | wc -l | tr -d ' ')
        ENTRY_COUNT=$(jq -s '[.[] | length] | add // 0' "${out_dir}"/*.json 2>/dev/null || echo "?")
        echo "[$(date -u +%H:%M:%SZ)] $env — done: $REQ_COUNT requests, $ENTRY_COUNT log entries → ${env}/"
        echo "ok_spikes" > "$status_file"

    } >> "$log_file" 2>&1

    # Write summary file (brace group above is not a subshell, SPIKE_LINES is accessible here)
    STATUS=$(cat "$status_file" 2>/dev/null || echo "error")
    # Format spike periods: strip leading "  !! SPIKE " and trailing "  interval=Nm"
    SPIKE_DETAIL=$(echo "$SPIKE_LINES" \
        | sed 's/^  !! SPIKE /               /' \
        | sed 's/  interval=[0-9]*m//')
    case "$STATUS" in
        ok_spikes)
            {
                echo "  [DONE]       $env — spikes found, results in ${OUTPUT_DIR}/${env}/"
                echo "$SPIKE_DETAIL"
            } > "${OUTPUT_DIR}/${env}.summary"
            ;;
        ok_no_spikes)
            echo "  [NO SPIKES]  $env" > "${OUTPUT_DIR}/${env}.summary"
            ;;
        no_requests)
            {
                echo "  [NO SAMPLES] $env — spikes found but no requests sampled"
                echo "$SPIKE_DETAIL"
            } > "${OUTPUT_DIR}/${env}.summary"
            ;;
        error)
            echo "  [ERROR]      $env — see ${OUTPUT_DIR}/${env}.log" > "${OUTPUT_DIR}/${env}.summary"
            ;;
    esac
}

# --- Run pipeline ---
PIDS=()

for env in "${ENVS[@]}"; do
    if [[ "$PARALLEL" == "true" ]]; then
        run_env "$env" &
        PIDS+=($!)
    else
        run_env "$env"
        cat "${OUTPUT_DIR}/${env}.summary" 2>/dev/null || echo "  [ERROR]      $env — no summary written"
    fi
done

if [[ "$PARALLEL" == "true" ]]; then
    echo "Running ${#ENVS[@]} environments in parallel, waiting for results..."
    echo ""
    wait "${PIDS[@]}"
    for env in "${ENVS[@]}"; do
        cat "${OUTPUT_DIR}/${env}.summary" 2>/dev/null || echo "  [ERROR]      $env — no summary written"
    done
fi

# --- Summary ---
echo ""
echo "================================================="
echo " Summary"
echo "================================================="

TOTAL_SPIKES=0
TOTAL_NO_SPIKES=0
TOTAL_ERRORS=0
TOTAL_NO_REQUESTS=0

for env in "${ENVS[@]}"; do
    STATUS=$(cat "${OUTPUT_DIR}/${env}.status" 2>/dev/null || echo "error")
    case "$STATUS" in
        ok_spikes)    TOTAL_SPIKES=$(( TOTAL_SPIKES + 1 )) ;;
        ok_no_spikes) TOTAL_NO_SPIKES=$(( TOTAL_NO_SPIKES + 1 )) ;;
        no_requests)  TOTAL_NO_REQUESTS=$(( TOTAL_NO_REQUESTS + 1 )) ;;
        error)        TOTAL_ERRORS=$(( TOTAL_ERRORS + 1 )) ;;
    esac
done

echo "  Investigated  : ${#ENVS[@]} environment(s)"
echo "  With spikes   : $TOTAL_SPIKES"
echo "  No spikes     : $TOTAL_NO_SPIKES"
echo "  No samples    : $TOTAL_NO_REQUESTS"
echo "  Errors        : $TOTAL_ERRORS"
echo ""
echo "  Output dir    : $OUTPUT_DIR"
if [[ $TOTAL_ERRORS -gt 0 ]]; then
    echo ""
    echo "  Failed environments (check .log files for details):"
    for env in "${ENVS[@]}"; do
        STATUS=$(cat "${OUTPUT_DIR}/${env}.status" 2>/dev/null || echo "error")
        if [[ "$STATUS" == "error" ]]; then
            echo "    - $env"
        fi
    done
fi
echo "================================================="
