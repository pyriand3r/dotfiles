SPOTIFY_EVENT="com.spotify.client.PlaybackStateChanged"

sketchybar --add event spotify_change $SPOTIFY_EVENT \
    --add item spotify-icon q \
    --set spotify-icon \
    icon= \
    icon.y_offset=1 \
    icon.font="$FONT_FACE:Bold:20.0" \
    label.drawing=off \
    background.drawing=off \
    script="$PLUGIN_DIR/spotify.sh" \
    --subscribe spotify-icon spotify_change mouse.clicked \
    --add item spotify-label q \
    --set spotify-label \
    label.drawing=off \
    background.drawing=off \
    --add bracket spotify spotify-icon spotify-label \
    --set spotify \
    background.color=$BG \
    background.corner_radius=5 \
    background.padding_right=5 \
    background.height=26
