#!/usr/bin/env bash
set -euo pipefail

STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/caffeine.state"

if command -v qs >/dev/null 2>&1; then
    QS="qs"
elif command -v quickshell >/dev/null 2>&1; then
    QS="quickshell"
else
    echo "caf.sh: quickshell/qs not found in PATH" >&2
    exit 1
fi

ipc_call() {
    "$QS" ipc call caffeine "$1"
}

notify_waybar() {
    pkill -sigrtmin+13 waybar 2>/dev/null || true
}

get_state() {
    local state
    if state="$(ipc_call state 2>/dev/null)"; then
        printf '%s\n' "${state//$'\r'/}"
    elif [[ -f "$STATE_FILE" ]]; then
        tr -d '[:space:]' < "$STATE_FILE"
        printf '\n'
    else
        printf 'sleep\n'
    fi
}

is_caffed() {
    [[ "$(get_state)" == "caffed" ]]
}

ACTION="${1:-}"

if [[ -z "$ACTION" ]]; then
    case "$(basename "$0")" in
        sleep.sh)  ACTION="sleep" ;;
        caffed.sh) ACTION="caffed" ;;
        *)         ACTION="toggle" ;;
    esac
fi

case "$ACTION" in
    sleep|off|normal)
        ipc_call sleep >/dev/null
        notify_waybar
        ;;
    caffed|on|caffeine)
        ipc_call caffed >/dev/null
        notify_waybar
        ;;
    toggle)
        ipc_call toggle >/dev/null
        notify_waybar
        ;;
    status)
        if is_caffed; then
            echo "Caffeinated"
        else
            echo "Sleepy"
        fi
        ;;
    is-caffed|is-caffeinated)
        if is_caffed; then
            exit 0
        else
            exit 1
        fi
        ;;
    is-sleep|is-sleepy)
        if is_caffed; then
            exit 1
        else
            exit 0
        fi
        ;;
    -h|--help)
        echo "Usage: $(basename "$0") [sleep|caffed|toggle|status|is-caffed|is-sleep]"
        echo "Controls duskqs native Quickshell idle profiles (normal sleep vs caffeinated)."
        ;;
    *)
        echo "Unknown action: $ACTION" >&2
        echo "Usage: $(basename "$0") [sleep|caffed|toggle|status|is-caffed|is-sleep]" >&2
        exit 1
        ;;
esac
