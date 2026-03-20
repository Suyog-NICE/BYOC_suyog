#!/usr/bin/env bash
# Common Kibana configuration shared across investigation scripts.
# Source this file: source "$(dirname "${BASH_SOURCE[0]}")/kibana-config.sh"
#
# Environment data (keys, names, kibanaInternal URLs) is read dynamically from:
# https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/environments.yml
# Requires: gh CLI authenticated with access to BrandEmbassy/developers-manifest

# File-based cache for environments.yml (shared across subprocess invocations)
_ENVIRONMENTS_YAML_CACHE_FILE="/tmp/dx-environments-yml-${USER}.cache"
_ENVIRONMENTS_YAML_CACHE_TTL=3600  # seconds

# Fetch environments.yml from developers-manifest, using a file cache with TTL
_get_environments_yaml() {
    # Use cache if it exists and is fresh enough
    if [[ -f "$_ENVIRONMENTS_YAML_CACHE_FILE" ]]; then
        local cache_age=$(( $(date +%s) - $(stat -c %Y "$_ENVIRONMENTS_YAML_CACHE_FILE" 2>/dev/null || stat -f %m "$_ENVIRONMENTS_YAML_CACHE_FILE" 2>/dev/null || echo 0) ))
        if (( cache_age < _ENVIRONMENTS_YAML_CACHE_TTL )); then
            cat "$_ENVIRONMENTS_YAML_CACHE_FILE"
            return 0
        fi
    fi

    local content
    content=$(gh api \
        -H "Accept: application/vnd.github.raw+json" \
        "repos/BrandEmbassy/developers-manifest/contents/devops/environments.yml" 2>/dev/null)

    if [[ -z "$content" ]]; then
        echo "ERROR: Failed to fetch environments.yml from developers-manifest" >&2
        echo "       Ensure gh CLI is authenticated: gh auth status" >&2
        return 1
    fi

    local tmpfile="${_ENVIRONMENTS_YAML_CACHE_FILE}.tmp.$$"
    echo "$content" > "$tmpfile"
    mv "$tmpfile" "$_ENVIRONMENTS_YAML_CACHE_FILE"
    echo "$content"
}

# Parse environments.yml once and populate lookup maps + ALL_ENVS.
# Maps are keyed by the yml 'key' field (e.g. ic-na1-prod, be-eu1-prod).
declare -A _KIBANA_URL_MAP=()   # key -> kibanaInternal URL
declare -A _KIBANA_NAME_MAP=()  # key -> human-readable name
ALL_ENVS=()                     # all keys that have a kibanaInternal URL, *-prod only
_KIBANA_MAP_LOADED=0            # flag to avoid re-fetching in the same shell session

_load_kibana_map() {
    # Already loaded in this shell session?
    [[ "$_KIBANA_MAP_LOADED" == "1" ]] && return 0

    local yaml_content
    yaml_content=$(_get_environments_yaml) || return 1

    # Parse YAML: extract (name, key, kibanaInternal) per environment block.
    # Output format: key|url|name  (one line per environment that has kibanaInternal)
    local parsed
    parsed=$(echo "$yaml_content" | awk '
        /^[[:space:]]*-[[:space:]]+name:/ {
            if (cur_key != "" && cur_url != "") {
                print cur_key "|" cur_url "|" cur_name
            }
            cur_name = $0
            gsub(/^[[:space:]]*-[[:space:]]+name:[[:space:]]+/, "", cur_name)
            gsub(/[[:space:]]+$/, "", cur_name)
            cur_key = ""; cur_url = ""
            next
        }
        /^[[:space:]]+key:[[:space:]]/ {
            cur_key = $0
            gsub(/^[[:space:]]+key:[[:space:]]+/, "", cur_key)
            gsub(/[[:space:]]+$/, "", cur_key)
            next
        }
        /^[[:space:]]+kibanaInternal:[[:space:]]/ {
            cur_url = $0
            gsub(/^[[:space:]]+kibanaInternal:[[:space:]]+/, "", cur_url)
            gsub(/[[:space:]]+$/, "", cur_url)
            next
        }
        END {
            if (cur_key != "" && cur_url != "") {
                print cur_key "|" cur_url "|" cur_name
            }
        }
    ')

    while IFS='|' read -r key url name; do
        [[ -z "$key" ]] && continue
        _KIBANA_URL_MAP["$key"]="$url"
        _KIBANA_NAME_MAP["$key"]="$name"
    done <<< "$parsed"

    # ALL_ENVS: only production environments (keys ending in -prod), sorted
    ALL_ENVS=()
    while IFS= read -r k; do
        ALL_ENVS+=("$k")
    done < <(printf '%s\n' "${!_KIBANA_URL_MAP[@]}" | grep -- '-prod$' | sort)

    _KIBANA_MAP_LOADED=1
}

# Resolve Kibana (kibanaInternal) URL for a given environment key.
# The key comes from the 'key' field in environments.yml (e.g. ic-na1-prod).
# Usage: url=$(get_kibana_url ic-na1-prod)
get_kibana_url() {
    local key="$1"

    _load_kibana_map || return 1

    local url="${_KIBANA_URL_MAP[$key]:-}"
    if [[ -z "$url" ]]; then
        echo "ERROR: Unknown environment key '$key'" >&2
        echo "       Available environments (from developers-manifest environments.yml):" >&2
        local k
        for k in $(printf '%s\n' "${!_KIBANA_URL_MAP[@]}" | sort); do
            printf "         %-25s  %s\n" "$k" "${_KIBANA_NAME_MAP[$k]}" >&2
        done
        return 1
    fi

    echo "$url"
}

# Populate maps eagerly so ALL_ENVS is available immediately after sourcing
_load_kibana_map || {
    echo "FATAL: Could not load Kibana environment map." >&2
    echo "       Ensure gh CLI is authenticated: gh auth status" >&2
    echo "       Ensure network access to github.com" >&2
}
