sketchybar --add item tunnelblick right \
    --set tunnelblick \
        icon=󱠽 \
        icon.color=$GREY \
        icon.y_offset=1 \
        icon.padding_left=7 \
        icon.padding_right=1 \
        update_freq=60 \
        click_script="$PLUGIN_DIR/tunnelblick.sh gkrebs" \
        script="$PLUGIN_DIR/tunnelblick.sh gkrebs true" \
    --subscribe tunnelblick system_woke
