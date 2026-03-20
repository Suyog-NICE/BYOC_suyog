#!/usr/bin/env bash
# parse-config.sh
# Extracts values from a YAML investigation config file.
# Parses YAML to JSON once (cached), then uses jq for all lookups.
#
# Source this file: source "$(dirname "${BASH_SOURCE[0]}")/parse-config.sh"
#
# Requires: python3 (with pyyaml), jq, a valid config YAML file path in CONFIG_FILE variable
#
# Functions:
#   config_get <dotted.path>              → print value at path (empty string if missing)
#   config_get_json <dotted.path>         → print value as JSON (for nested objects/arrays)
#   config_get_default <dotted.path> <default> → print value or default if missing
#   config_build_es_query <dotted.path>   → print the ES query JSON at path, ready for curl

# Cached JSON file path — set lazily by _ensure_config_json
_CONFIG_JSON_CACHE=""
_CONFIG_JSON_SOURCE=""

_ensure_config_json() {
    # Re-convert if CONFIG_FILE changed or cache doesn't exist yet
    if [[ "$_CONFIG_JSON_SOURCE" == "$CONFIG_FILE" && -n "$_CONFIG_JSON_CACHE" && -f "$_CONFIG_JSON_CACHE" ]]; then
        return 0
    fi

    [[ -z "$CONFIG_FILE" ]] && { echo "ERROR: CONFIG_FILE is not set." >&2; return 1; }
    [[ -f "$CONFIG_FILE" ]] || { echo "ERROR: CONFIG_FILE not found: $CONFIG_FILE" >&2; return 1; }

    _CONFIG_JSON_CACHE="/tmp/parse-config-cache-$$.json"
    trap 'rm -f "$_CONFIG_JSON_CACHE" 2>/dev/null' EXIT
    python3 -c "
import yaml, sys, json
with open(sys.argv[1]) as f:
    print(json.dumps(yaml.safe_load(f)))
" "$CONFIG_FILE" > "$_CONFIG_JSON_CACHE" || { echo "ERROR: Failed to parse config YAML." >&2; return 1; }

    _CONFIG_JSON_SOURCE="$CONFIG_FILE"
}

config_get() {
    local path="$1"
    _ensure_config_json || return 1

    local jq_path="."
    IFS='.' read -ra keys <<< "$path"
    for key in "${keys[@]}"; do
        jq_path="${jq_path}[\"${key}\"]"
    done

    local result
    result=$(jq -r "${jq_path} // empty" "$_CONFIG_JSON_CACHE" 2>/dev/null)

    if [[ -z "$result" ]]; then
        return 0
    fi

    # If the result is a JSON object/array, print as JSON; otherwise print raw
    if echo "$result" | jq -e 'type == "object" or type == "array"' >/dev/null 2>&1; then
        echo "$result" | jq -c '.'
    else
        echo "$result"
    fi
}

config_get_json() {
    local path="$1"
    _ensure_config_json || return 1

    local jq_path="."
    IFS='.' read -ra keys <<< "$path"
    for key in "${keys[@]}"; do
        jq_path="${jq_path}[\"${key}\"]"
    done

    jq -c "${jq_path} // null" "$_CONFIG_JSON_CACHE" 2>/dev/null || echo "null"
}

config_get_default() {
    local path="$1"
    local default="$2"
    local result
    result=$(config_get "$path")
    echo "${result:-$default}"
}

config_build_es_query() {
    local path="$1"
    config_get_json "$path"
}
