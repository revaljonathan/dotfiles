#!/bin/bash
ACTION=$1
case $ACTION in
up)
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+
    ;;
down)
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
    ;;
mute)
    wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
    ;;
esac

OUT=$(wpctl get-volume @DEFAULT_AUDIO_SINK@)
VOLUME=$(awk '{print int($2 * 100 + 0.5)}' <<< "$OUT")
MUTED=$(grep -c MUTED <<< "$OUT")

quickshell ipc call bar osd vol "$VOLUME" "$MUTED"
