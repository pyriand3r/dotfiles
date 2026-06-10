#!/usr/bin/env bash
# usage.sh - Claude usage via OAuth (keychain) credentials.
# Makes a minimal POST to api.anthropic.com/v1/messages and reads rate limit
# data from response headers — the only supported OAuth usage path.
#
# Sourced by plugin.sh; exports:
#   PCT_5H        – integer 0-100
#   RESET_5H      – Unix timestamp of next 5h reset (or empty)
#   PCT_7D        – integer 0-100
#   RESET_7D      – Unix timestamp of next 7d reset (or empty)

# Read the Claude Code OAuth access token from the macOS keychain.
# Falls back to CLAUDE_SESSION_KEY env var override.
_get_access_token() {
    if [[ -n "$CLAUDE_SESSION_KEY" ]]; then
        echo "$CLAUDE_SESSION_KEY"
        return 0
    fi

    if ! command -v security &>/dev/null; then
        echo "sketchybar-claude-usage: 'security' binary not found (not macOS?)" >&2
        return 1
    fi

    local raw
    raw=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null)
    if [[ -z "$raw" ]]; then
        echo "sketchybar-claude-usage: no 'Claude Code-credentials' entry in keychain" >&2
        return 1
    fi

    local token
    token=$(echo "$raw" | jq -r '.claudeAiOauth.accessToken // empty' 2>/dev/null)
    if [[ -z "$token" ]]; then
        echo "sketchybar-claude-usage: keychain entry has no .claudeAiOauth.accessToken field" >&2
        return 1
    fi

    echo "$token"
}

# Fetch usage and populate globals PCT_5H, RESET_5H, PCT_7D, RESET_7D.
# Returns 0 on success, 1 on auth error, 2 on network/other error.
fetch_usage() {
    if ! command -v jq &>/dev/null; then
        echo "sketchybar-claude-usage: 'jq' is required but not installed (brew install jq)" >&2
        return 1
    fi

    local token
    token=$(_get_access_token)
    if [[ -z "$token" ]]; then
        return 1
    fi

    # Minimal POST to get rate limit headers. Response body is discarded.
    local headers http_code
    headers=$(curl -sS --max-time 15 \
        -D - -o /dev/null \
        -w "\nHTTP_CODE:%{http_code}" \
        -X POST \
        -H "Authorization: Bearer ${token}" \
        -H "Content-Type: application/json" \
        -H "User-Agent: claude-code/2.1.5" \
        -H "anthropic-beta: oauth-2025-04-20" \
        -H "anthropic-version: 2023-06-01" \
        -d '{"model":"claude-haiku-4-5-20251001","max_tokens":1,"messages":[{"role":"user","content":"hi"}]}' \
        "https://api.anthropic.com/v1/messages" 2>/dev/null)

    http_code=$(echo "$headers" | grep "^HTTP_CODE:" | cut -d: -f2)

    if [[ "$http_code" == "401" || "$http_code" == "403" ]]; then
        return 1
    fi

    if [[ -z "$http_code" || "$http_code" != "200" ]]; then
        return 2
    fi

    # Extract utilization (0.0-1.0) and reset (Unix timestamp) from headers.
    local util_5h reset_5h util_7d reset_7d
    util_5h=$(echo "$headers"  | grep -i "^anthropic-ratelimit-unified-5h-utilization:" | awk '{print $2}' | tr -d '\r')
    reset_5h=$(echo "$headers" | grep -i "^anthropic-ratelimit-unified-5h-reset:"       | awk '{print $2}' | tr -d '\r')
    util_7d=$(echo "$headers"  | grep -i "^anthropic-ratelimit-unified-7d-utilization:" | awk '{print $2}' | tr -d '\r')
    reset_7d=$(echo "$headers" | grep -i "^anthropic-ratelimit-unified-7d-reset:"       | awk '{print $2}' | tr -d '\r')

    # Convert utilization float to integer percentage
    PCT_5H=$(echo "${util_5h:-0}" | awk '{printf "%d", $1 * 100}')
    PCT_7D=$(echo "${util_7d:-0}" | awk '{printf "%d", $1 * 100}')

    RESET_5H="${reset_5h:-}"
    RESET_7D="${reset_7d:-}"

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
