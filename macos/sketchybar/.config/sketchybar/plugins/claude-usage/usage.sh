#!/usr/bin/env bash
# usage.sh - Claude usage via omp (oh-my-pi) usage report.
# Reads `omp usage --provider anthropic --json`; no API request of its own.
#
# Sourced by plugin.sh; exports:
#   PCT_5H        – integer 0-100
#   RESET_5H      – Unix timestamp of next 5h reset (or empty)
#   PCT_7D        – integer 0-100
#   RESET_7D      – Unix timestamp of next 7d reset (or empty)

# sketchybar runs scripts with a minimal PATH; omp and jq live in Homebrew.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

: "${UPDATE_INTERVAL:=120}"

# Print omp's anthropic usage report as JSON. Non-zero on failure/empty output.
_omp_report() {
    local out
    out=$(omp usage --provider anthropic --json 2>/dev/null) || return 1
    [[ -n "$out" ]] || return 1
    printf '%s\n' "$out"
}

# Fetch usage and populate globals PCT_5H, RESET_5H, PCT_7D, RESET_7D.
# Returns 0 on success, 1 on auth error, 2 on other error.
fetch_usage() {
    if ! command -v jq &>/dev/null; then
        echo "sketchybar-claude-usage: 'jq' is required but not installed (brew install jq)" >&2
        return 2
    fi
    if ! command -v omp &>/dev/null; then
        echo "sketchybar-claude-usage: 'omp' not found in PATH" >&2
        return 2
    fi

    local json age_ms
    json=$(_omp_report) || return 2

    # omp caches reports for ~5 min; refetch once if older than our poll interval.
    age_ms=$(jq -r '(.generatedAt - (.reports[0].fetchedAt // .generatedAt)) | floor' <<<"$json" 2>/dev/null)
    if [[ "$age_ms" =~ ^[0-9]+$ ]] && (( age_ms > UPDATE_INTERVAL * 1000 )); then
        omp usage invalidate --provider anthropic >/dev/null 2>&1
        json=$(_omp_report) || return 2
    fi

    if [[ $(jq -r '.reports | length' <<<"$json" 2>/dev/null) == "0" ]]; then
        echo "sketchybar-claude-usage: omp has no anthropic account (run: omp login anthropic)" >&2
        return 1
    fi

    # Shared 5h/7d windows only; per-model tiers (e.g. anthropic:7d:fable) are ignored.
    # Four lines: pct5h, reset5h, pct7d, reset7d (missing window -> 0 / empty).
    local out
    out=$(jq -r '
        def win($id): (first(.reports[0].limits[]? | select(.id == $id)) // {});
        def pct: ((.amount.usedFraction // 0) * 100 | floor);
        def reset: (if .window.resetsAt then (.window.resetsAt / 1000 | floor) else "" end);
        (win("anthropic:5h") | pct, reset), (win("anthropic:7d") | pct, reset)
        ' <<<"$json" 2>/dev/null) || return 2
    [[ -n "$out" ]] || return 2

    { read -r PCT_5H; read -r RESET_5H; read -r PCT_7D; read -r RESET_7D; } <<<"$out"
    return 0
}

# Format seconds until reset as "1h23m" or "45m".
# Usage: format_countdown <unix_timestamp>
format_countdown() {
    local reset_ts=$1
    [[ -z "$reset_ts" ]] && return

    local now diff
    now=$(date +%s)
    diff=$(( reset_ts - now ))
    (( diff <= 0 )) && return

    local days hours minutes
    days=$(( diff / 86400 ))
    hours=$(( (diff % 86400) / 3600 ))
    minutes=$(( (diff % 3600) / 60 ))

    if (( days > 0 )); then
        echo "${days}d${hours}h"
    elif (( hours > 0 )); then
        echo "${hours}h${minutes}m"
    else
        echo "${minutes}m"
    fi
}
