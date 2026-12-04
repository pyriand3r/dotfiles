sketchybar --add item dark_mode right \
    --set dark_mode \
        icon= \
        icon.color=$GREEN \
        icon.y_offset=1 \
        icon.padding_left=7 \
        icon.padding_right=1 \
        click_script="$PLUGIN_DIR/dark-mode-switcher.sh true" \
        script="$PLUGIN_DIR/dark-mode-switcher.sh"
