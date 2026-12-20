#!/bin/bash
# Quick screenshot capture: grabs the active monitor directly and copies to clipboard

pictures="${XDG_PICTURES_DIR:-}"
[ -n "$pictures" ] || pictures=$(xdg-user-dir PICTURES 2>/dev/null) || pictures=""
dir="${pictures:-$HOME/Pictures}/Screenshots"
mkdir -p "$dir" || exit 1
file=$(mktemp --suffix=.png "$dir/shot-$(date +'%Y%m%d-%H%M%S')-XXXXXXXX") || exit 1

# Keep the previous shot's toast out of this one; 0.5s lets the notch slide it away.
[ "$(qs ipc call island dropToasts rishot 2>/dev/null)" = true ] && sleep 0.5

mon=$(hyprctl monitors -j 2>/dev/null | jq -r '(.[] | select(.focused) | .name) // empty' 2>/dev/null)

args=()
[ -z "$mon" ] || args=(-o "$mon")
if grim "${args[@]}" "$file" && [ -s "$file" ]; then
    wl-copy --type image/png < "$file"
    notify-send -a rishot -i "$file" "Screenshot copied" "Fullscreen copied to clipboard" 2>/dev/null || true
else
    rm -f -- "$file"
    exit 1
fi
