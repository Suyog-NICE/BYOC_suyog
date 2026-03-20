#!/usr/bin/env bash
# investigate-all-envs.sh
# Runs the full config-driven investigation pipeline across all (or selected) environments in parallel:
#   detect-spikes → sample-from-spikes → fetch-related-logs
#
# Usage:
#   KIBANA_BASIC_AUTH="<base64>" ./investigate-all-envs.sh --config <path> [OPTIONS]
#
# Environment variables:
#   KIBANA_BASIC_AUTH   Base64-encoded "user:password" for Kibana (required)
#
# Options:
#   --config PATH     Path to investigation config YAML (required)
#   --envs ENV,...    Comma-separated environment keys (default: all prod)
#   --output-dir DIR  Output directory (default: investigation-YYYYMMDD-HHMMSS)
#   --period N        Min consecutive buckets for spike (default: from config or 1)
#   --time-range N    Look back N hours (default: from config or 24)
#   --interval N      Histogram interval in minutes (default: from config or 30)
#   --segments N      Segments per spike (default: from config or 10)
#   --count N         Samples per segment (default: from config or 5)
#   --size N          Max log entries per related-logs fetch (default: from config or 500)
#   --no-parallel     Run environments sequentially
#   -v                Verbose
#   -vv               Very verbose

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kibana-config.sh"
source "${SCRIPT_DIR}/parse-config.sh"

for cmd in curl jq python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command '$cmd' not found." >&2; exit 1; }
done

[[ -z "${KIBANA_BASIC_AUTH:-}" ]] && { echo "ERROR: KIBANA_BASIC_AUTH not set." >&2; exit 1; }

CONFIG_FILE="${CONFIG_FILE:-}"
ENVS_RAW=""
OUTPUT_DIR="investigation-$(date +%Y%m%d-%H%M%S)"
PERIOD=""
TIME_RANGE=""
TIME_RANGE_EXPLICIT=false
INTERVAL=""
SEGMENTS=""
COUNT=""
SIZE=""
FROM_TS=""
TO_TS=""
PARALLEL=true
VERBOSITY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)      CONFIG_FILE="$2";  shift 2 ;;
        --envs)        ENVS_RAW="$2";    shift 2 ;;
        --output-dir)  OUTPUT_DIR="$2";   shift 2 ;;
        --period)      PERIOD="$2";       shift 2 ;;
        --time-range)  TIME_RANGE="$2"; TIME_RANGE_EXPLICIT=true; shift 2 ;;
        --interval)    INTERVAL="$2";     shift 2 ;;
        --segments)    SEGMENTS="$2";     shift 2 ;;
        --count)       COUNT="$2";        shift 2 ;;
        --size)        SIZE="$2";         shift 2 ;;
        --from-ts)     FROM_TS="$2";      shift 2 ;;
        --to-ts)       TO_TS="$2";        shift 2 ;;
        --no-parallel) PARALLEL=false;    shift ;;
        -vv)           VERBOSITY=2;       shift ;;
        -v)            VERBOSITY=1;       shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

[[ -z "$CONFIG_FILE" ]] && { echo "ERROR: --config is required." >&2; exit 1; }

# --- Read defaults from config ---
INVESTIGATION_NAME=$(config_get_default "name" "investigation")
[[ -z "$PERIOD" ]]     && PERIOD=$(config_get_default "spike_detection.min_consecutive_buckets" "1")
[[ -z "$TIME_RANGE" ]] && TIME_RANGE=$(config_get_default "spike_detection.time_range_hours" "24")
[[ -z "$INTERVAL" ]]   && INTERVAL=$(config_get_default "spike_detection.histogram_interval_minutes" "30")
[[ -z "$SEGMENTS" ]]   && SEGMENTS=$(config_get_default "spike_detection.segments_per_spike" "10")
[[ -z "$COUNT" ]]      && COUNT=$(config_get_default "spike_detection.samples_per_segment" "5")
[[ -z "$SIZE" ]]       && SIZE=$(config_get_default "direct_investigation.max_per_group" "500")

# Pass --time-range to fetch only when explicitly set by user (config defaults may differ per section)
FETCH_TIME_ARGS=()
[[ "$TIME_RANGE_EXPLICIT" == true ]] && FETCH_TIME_ARGS=(--time-range "$TIME_RANGE")
[[ -n "$FROM_TS" ]] && FETCH_TIME_ARGS+=(--from-ts "$FROM_TS" --to-ts "$TO_TS")

# Resolve env list
if [[ -n "$ENVS_RAW" ]]; then
    mapfile -t ENVS < <(echo "$ENVS_RAW" | tr ',' '\n' | tr -d ' ' | grep -v '^$')
else
    ENVS=("${ALL_ENVS[@]}")
fi

# Validate envs
INVALID_ENVS=()
for env in "${ENVS[@]}"; do
    [[ -z "${_KIBANA_URL_MAP[$env]:-}" ]] && INVALID_ENVS+=("$env")
done
if [[ ${#INVALID_ENVS[@]} -gt 0 ]]; then
    echo "ERROR: Unknown environment key(s): ${INVALID_ENVS[*]}" >&2
    echo "       Available:" >&2
    for k in $(printf '%s\n' "${!_KIBANA_URL_MAP[@]}" | sort); do
        printf "         %-25s  %s\n" "$k" "${_KIBANA_NAME_MAP[$k]:-}" >&2
    done
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

# Copy config to output dir for reproducibility
cp "$CONFIG_FILE" "${OUTPUT_DIR}/config.yml"

echo "================================================="
echo " Multi-environment investigation: ${INVESTIGATION_NAME}"
echo "================================================="
echo "  Config        : $(basename "$CONFIG_FILE")"
echo "  Environments  : ${#ENVS[@]} (${ENVS[*]})"
echo "  Output dir    : $OUTPUT_DIR"
echo "  Time range    : last ${TIME_RANGE}h  |  interval: ${INTERVAL}m"
echo "  Spike period  : >= ${PERIOD} consecutive bucket(s)"
echo "  Sample        : ${SEGMENTS} segments x ${COUNT} samples"
echo "  Parallel      : $PARALLEL"
echo "-------------------------------------------------"
echo ""

# --- Per-environment pipeline ---
run_env() {
    local env="$1"
    local log_file="${OUTPUT_DIR}/${env}.log"
    local status_file="${OUTPUT_DIR}/${env}.status"
    local out_dir="${OUTPUT_DIR}/${env}"
    local sample_dir="${out_dir}/.samples"
    SPIKE_LINES=""

    {
        echo "[$(date -u +%H:%M:%SZ)] Starting $env"

        VERB_FLAG=""
        [[ $VERBOSITY -eq 1 ]] && VERB_FLAG="-v"
        [[ $VERBOSITY -ge 2 ]] && VERB_FLAG="-vv"

        # Step 1: detect spikes
        SPIKE_OUTPUT=$(KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
            "${SCRIPT_DIR}/detect-spikes.sh" "$env" \
            --config "$CONFIG_FILE" \
            --period "$PERIOD" \
            --time-range "$TIME_RANGE" \
            --interval "$INTERVAL" \
            ${FROM_TS:+--from-ts "$FROM_TS"} \
            ${TO_TS:+--to-ts "$TO_TS"} \
            ${VERB_FLAG:+"$VERB_FLAG"} \
            2>&1) || {
            echo "[$(date -u +%H:%M:%SZ)] ERROR: detect-spikes failed for $env"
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

        # Step 2: sample from each spike
        ALL_VALUES=""
        while IFS= read -r spike_line; do
            SAMPLE_OUTPUT=$(echo "$spike_line" | \
                KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
                "${SCRIPT_DIR}/sample-from-spikes.sh" "$env" \
                --config "$CONFIG_FILE" \
                --segments "$SEGMENTS" \
                --count "$COUNT" \
                --output-dir "$sample_dir" \
                ${VERB_FLAG:+"$VERB_FLAG"} \
                2>&1) || {
                echo "[$(date -u +%H:%M:%SZ)] WARN: sample-from-spikes failed for a spike in $env — skipping"
                echo "$SAMPLE_OUTPUT"
                continue
            }
            # Extract first token per line (correlation value)
            ALL_VALUES+="$(echo "$SAMPLE_OUTPUT" | grep -E '^\s+\S' | awk '{print $1}' || true)"$'\n'
        done <<< "$SPIKE_LINES"

        VALUES=$(echo "$ALL_VALUES" | grep -v '^$' | sort -u | head -n "$((SEGMENTS * COUNT))" || true)

        if [[ -z "$VALUES" ]]; then
            echo "[$(date -u +%H:%M:%SZ)] No correlation values sampled for $env"
            echo "no_samples" > "$status_file"
            return
        fi

        VALUE_COUNT=$(echo "$VALUES" | wc -l | tr -d ' ')
        echo "[$(date -u +%H:%M:%SZ)] $env — sampled $VALUE_COUNT correlation value(s)"

        # Step 3: fetch related logs
        echo "$VALUES" | \
            KIBANA_BASIC_AUTH="$KIBANA_BASIC_AUTH" \
            "${SCRIPT_DIR}/fetch-related-logs.sh" "$env" \
            --config "$CONFIG_FILE" \
            --size "$SIZE" \
            --output-dir "$out_dir" \
            "${FETCH_TIME_ARGS[@]}" \
            ${VERB_FLAG:+"$VERB_FLAG"} \
            2>&1 || {
            # Tolerate partial failures: if files were written, proceed anyway
            PARTIAL_COUNT=$(find "$out_dir" -maxdepth 1 -name "*.json" -not -name "attributes.json" 2>/dev/null | wc -l | tr -d ' ')
            if [[ "$PARTIAL_COUNT" -eq 0 ]]; then
                echo "[$(date -u +%H:%M:%SZ)] ERROR: fetch-related-logs failed for $env (no files written)"
                echo "error" > "$status_file"
                return
            fi
            echo "[$(date -u +%H:%M:%SZ)] WARN: fetch-related-logs had partial failures for $env ($PARTIAL_COUNT files written — proceeding)"
        }

        # Fallback: if fetch-related-logs returned no log entries, use sampled spike events
        _fetched_count=0
        if [[ -d "$out_dir" ]]; then
            _fc=$(find "$out_dir" -maxdepth 1 -name "*.json" -not -name "attributes.json" 2>/dev/null | wc -l | tr -d ' ')
            if [[ "$_fc" -gt 0 ]]; then
                _fetched_count=$(find "$out_dir" -maxdepth 1 -name "*.json" -not -name "attributes.json" -print0 \
                    | xargs -0 jq -s '[.[] | length] | add // 0' 2>/dev/null || echo "0")
            fi
        fi
        if [[ "$_fetched_count" -eq 0 && -d "$sample_dir" ]]; then
            mapfile -t _sample_files < <(find "$sample_dir" -maxdepth 1 -name "sample_*.json" 2>/dev/null)
            if [[ "${#_sample_files[@]}" -gt 0 ]]; then
                echo "[$(date -u +%H:%M:%SZ)] WARN: No related logs found for $env — using ${#_sample_files[@]} sampled spike events as fallback"
                mkdir -p "$out_dir"
                for _sf in "${_sample_files[@]}"; do
                    cp "$_sf" "${out_dir}/$(basename "$_sf")"
                done
            fi
        fi

        REQ_COUNT=$(find "$out_dir" -maxdepth 1 -name "*.json" | wc -l | tr -d ' ')
        ENTRY_COUNT=$(jq -s '[.[] | length] | add // 0' "${out_dir}"/*.json 2>/dev/null || echo "?")
        echo "[$(date -u +%H:%M:%SZ)] $env — done: $REQ_COUNT files, $ENTRY_COUNT log entries -> ${env}/"
        echo "ok_spikes" > "$status_file"

    } >> "$log_file" 2>&1

    # Write summary
    STATUS=$(cat "$status_file" 2>/dev/null || echo "error")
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
        no_samples)
            {
                echo "  [NO SAMPLES] $env — spikes found but no values sampled"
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
TOTAL_NO_SAMPLES=0

for env in "${ENVS[@]}"; do
    STATUS=$(cat "${OUTPUT_DIR}/${env}.status" 2>/dev/null || echo "error")
    case "$STATUS" in
        ok_spikes)    TOTAL_SPIKES=$(( TOTAL_SPIKES + 1 )) ;;
        ok_no_spikes) TOTAL_NO_SPIKES=$(( TOTAL_NO_SPIKES + 1 )) ;;
        no_samples)   TOTAL_NO_SAMPLES=$(( TOTAL_NO_SAMPLES + 1 )) ;;
        error)        TOTAL_ERRORS=$(( TOTAL_ERRORS + 1 )) ;;
    esac
done

echo "  Investigation : ${INVESTIGATION_NAME}"
echo "  Investigated  : ${#ENVS[@]} environment(s)"
echo "  With spikes   : $TOTAL_SPIKES"
echo "  No spikes     : $TOTAL_NO_SPIKES"
echo "  No samples    : $TOTAL_NO_SAMPLES"
echo "  Errors        : $TOTAL_ERRORS"
echo ""
echo "  Output dir    : $OUTPUT_DIR"
if [[ $TOTAL_ERRORS -gt 0 ]]; then
    echo ""
    echo "  Failed environments (check .log files):"
    for env in "${ENVS[@]}"; do
        STATUS=$(cat "${OUTPUT_DIR}/${env}.status" 2>/dev/null || echo "error")
        [[ "$STATUS" == "error" ]] && echo "    - $env"
    done
fi
echo "================================================="
