#!/usr/bin/env bash
# plugin.sh - SketchyBar Claude usage plugin (omp usage report).
# Single item per bar: colored background pill + icon/percent/time label.
#
# Required sketchybarrc items: claude.5h  (and claude.7d if SHOW_7D_BAR=true)

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[[ -f "${PLUGIN_DIR}/.env" ]] && source "${PLUGIN_DIR}/.env"

: "${SHOW_5H_BAR:=true}"
: "${SHOW_5H_PERCENT:=true}"
: "${SHOW_5H_RESET:=false}"

: "${SHOW_7D_BAR:=false}"
: "${SHOW_7D_PERCENT:=true}"
: "${SHOW_7D_RESET:=false}"

: "${ICON_5H:=⏱}"
: "${ICON_7D:=📅}"

: "${COLOR_LOW:=0xff50fa7b}"
: "${COLOR_MEDIUM:=0xffffb86c}"
: "${COLOR_HIGH:=0xffff5555}"
: "${COLOR_LABEL:=0xff000000}"

: "${BAR_HEIGHT:=20}"
: "${BAR_CORNER_RADIUS:=4}"

source "${PLUGIN_DIR}/usage.sh"

_pick_color() {
    local pct=$1
    if   (( pct >= 85 )); then echo "$COLOR_HIGH"
    elif (( pct >= 60 )); then echo "$COLOR_MEDIUM"
    else                        echo "$COLOR_LOW"
    fi
}

_build_label() {
    local icon=$1 pct=$2 show_pct=$3 show_reset=$4 countdown=$5
    local text="$icon"
    [[ "$show_pct"   == "true" ]]                    && text+=" ${pct}%"
    [[ "$show_reset" == "true" && -n "$countdown" ]] && text+=" ${countdown}"
    echo -n "$text"
}

_set_item() {
    local name=$1 label=$2 bg_color=$3
    sketchybar --set "$name" \
        label="$label" \
        label.color="$COLOR_LABEL" \
        background.color="$bg_color" \
        background.height=$BAR_HEIGHT \
        background.corner_radius=$BAR_CORNER_RADIUS \
        background.drawing=on
}

_set_error() {
    local name=$1 icon=$2 msg=$3
    sketchybar --set "$name" \
        label="${icon} ${msg}" \
        label.color=0xffaaaaaa \
        background.drawing=off
}

fetch_usage
fetch_status=$?

if [[ $fetch_status -eq 1 ]]; then
    [[ "$SHOW_5H_BAR" == "true" ]] && _set_error "claude.5h" "$ICON_5H" "AUTH"
    [[ "$SHOW_7D_BAR" == "true" ]] && _set_error "claude.7d" "$ICON_7D" "AUTH"
    exit 0
fi

if [[ $fetch_status -eq 2 ]]; then
    [[ "$SHOW_5H_BAR" == "true" ]] && _set_error "claude.5h" "$ICON_5H" "--"
    [[ "$SHOW_7D_BAR" == "true" ]] && _set_error "claude.7d" "$ICON_7D" "--"
    exit 0
fi

if [[ "$SHOW_5H_BAR" == "true" ]]; then
    countdown_5h=$(format_countdown "$RESET_5H")
    label_5h=$(_build_label "$ICON_5H" "$PCT_5H" "$SHOW_5H_PERCENT" "$SHOW_5H_RESET" "$countdown_5h")
    color_5h=$(_pick_color "$PCT_5H")
    _set_item "claude.5h" "$label_5h" "$color_5h"
fi

if [[ "$SHOW_7D_BAR" == "true" ]]; then
    countdown_7d=$(format_countdown "$RESET_7D")
    label_7d=$(_build_label "$ICON_7D" "$PCT_7D" "$SHOW_7D_PERCENT" "$SHOW_7D_RESET" "$countdown_7d")
    color_7d=$(_pick_color "$PCT_7D")
    _set_item "claude.7d" "$label_7d" "$color_7d"
fi
