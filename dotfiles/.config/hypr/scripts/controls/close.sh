#!/bin/bash
# Super+X: close the active window. If the app only hid to the tray (still alive, no mapped window left), quit it.
pid=$(hyprctl activewindow -j | jq -r '.pid // empty')
[ -n "$pid" ] || exit 0
hyprctl dispatch 'hl.dsp.window.close()'
for _ in $(seq 10); do
    sleep 0.1
    hyprctl clients -j | jq -e --argjson p "$pid" 'any(.[]; .pid == $p and .mapped)' >/dev/null || break
done
# shortcut: only SIGTERM; add kill -9 after a wait if some app ignores it
kill -0 "$pid" 2>/dev/null && ! hyprctl clients -j | jq -e --argjson p "$pid" 'any(.[]; .pid == $p and .mapped)' >/dev/null && kill "$pid"
