# 7-day limit (shown with SHOW_7D_BAR=true in plugins/claude-usage/.env)
sketchybar --add item claude.7d right \
    --set claude.7d \
        update_freq=0 \
        label.font="$FONT_FACE:Bold:12.0" \
        label.padding_left=-5 \
        label.padding_right=6

# 5-hour limit (always shown)
sketchybar --add item claude.5h right \
    --set claude.5h \
        update_freq=120 \
        script="$PLUGIN_DIR/claude-usage/plugin.sh" \
        label.font="$FONT_FACE:Bold:12.0" \
        label.padding_left=-5 \
        label.padding_right=6
