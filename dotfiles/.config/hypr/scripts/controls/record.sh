#!/bin/bash
# Record an area or a whole monitor, with the computer's sound, into Videos/Recordings.
# Usage: record.sh area|<monitor> <microphone: true|false> <colour of the area's border>
#        record.sh stop    fails when nothing was being picked or recorded

run="$XDG_RUNTIME_DIR/recording" # pid of slurp, then of the recorder; the island's red dot watches it
running=(-F "$run" 'slurp|gpu-screen')

if [ "$1" = stop ]; then
    exec pkill "${running[@]}" 2>/dev/null
fi
pgrep "${running[@]}" >/dev/null 2>&1 && exit

# In the background, because a shell can only save the pid of a job.
tracked() { "$@" & echo $! >"$run"; wait $!; }
toast() { notify-send -a Recording -i camera-video "$@"; }

sleep 0.3 # the menu slides away first
target=$1
if [ "$target" = area ]; then
    read -r w h pos <<<"$(tracked slurp -b 00000066 -c "$3" -w 2 -f '%w %h +%x+%y')"
    # h264 needs even sizes, or it adds a black line; multiples of 4 stay even at scale 1.5
    ((w -= w % 4, h -= h % 4))
    # cancelled, or a click without a drag
    ((w > 0 && h > 0)) || { rm -f "$run"; exit; }
    target=${w}x$h$pos
    sleep 0.5 # the dimming fades out
fi

sound=default_output
[ "$2" = true ] && sound+="|default_input"
videos=$(xdg-user-dir VIDEOS 2>/dev/null)
file="${videos:-$HOME/Videos}/Recordings/$(date +%Y-%m-%d_%H-%M-%S).mp4"
mkdir -p "${file%/*}"

# h264, aac and a constant frame rate play and edit everywhere
log=$(tracked gpu-screen-recorder -w "$target" -a "$sound" -k h264 -ac aac -fm cfr -f 60 -fallback-cpu-encoding yes -v no -o "$file" 2>&1)
status=$?
rm -f "$run"

if [ $status -eq 0 ] && [ -s "$file" ]; then
    [ "$(toast -A open=Open "Recording saved" "${file##*/}")" = open ] && xdg-open "$file"
else
    toast -u critical "Recording failed" "$(grep -m1 'gsr error' <<<"$log")"
fi
