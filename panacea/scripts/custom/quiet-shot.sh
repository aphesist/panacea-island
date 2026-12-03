#!/bin/bash
# Quiet screenshot (Ctrl+Print): like Print (scripts/shot.sh), a region of a freeze-frame,
# but the app you're in notices nothing: it keeps the keyboard and the pointer (slurp's
# overlay took both: a browser blurred, its page saw the pointer leave).
#
# The shell shows the frozen frame on a layer the pointer passes through (portal-patch:
# freezeSelect) and draws the box; Hyprland's "shot" submap (hypr/custom/quiet-shot.lua)
# takes the clicks with binds, which move no focus. Drag a box; a click takes that screen;
# right-click or Esc cancels. The submap writes the result to $SEL; this waits on it.
set -u
CFG="$HOME/.config/panacea"
DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
RUN="${XDG_RUNTIME_DIR:-/tmp}"
SEL="$RUN/panacea-shot-sel"
DRAG="$RUN/panacea-shot-drag"
SHOT=""; FROZEN=0; SUBMAP=0

ipc() { qs -c "$CFG" ipc call pill "$@" >/dev/null 2>&1 9>&-; }
cleanup() {
    [ "$SUBMAP" = 1 ] && hyprctl dispatch 'hl.dsp.submap("reset")' >/dev/null 2>&1
    [ "$FROZEN" = 1 ] && ipc unfreeze
    [ -n "$SHOT" ] && rm -f -- "$SHOT"
    rm -f -- "$SEL" "$DRAG"
}
trap cleanup EXIT INT TERM HUP

# one at a time (the lock is fd 9; nothing that outlives this script may inherit it, or the
# next Ctrl+Print finds it taken: wl-copy stays behind to serve the clipboard)
exec 9>"$RUN/panacea-quiet-shot.run"
flock -n 9 || exit 0

rm -f -- "$SEL"; : > "$DRAG"
SHOT=$(mktemp -p "$RUN" panacea-shot.XXXXXXXX.ppm) || exit 1
grim -t ppm "$SHOT" 2>/dev/null || exit 1
ipc freezeSelect "$SHOT" || exit 1
FROZEN=1
hyprctl dispatch 'hl.dsp.submap("shot")' >/dev/null 2>&1 && SUBMAP=1

for _ in $(seq 1 2400); do [ -s "$SEL" ] && break; sleep 0.05; done   # up to 2 minutes
GEOM=$(cat "$SEL" 2>/dev/null)
[ "$SUBMAP" = 1 ] && { hyprctl dispatch 'hl.dsp.submap("reset")' >/dev/null 2>&1; SUBMAP=0; }
ipc unfreeze; FROZEN=0
case "$GEOM" in ""|cancel) exit 0 ;; esac

mkdir -p "$DIR" || exit 1
OUT="$DIR/$(date +'Screenshot_%Y-%m-%d_%H-%M-%S').png"
python3 "$CFG/scripts/shotcrop.py" "$SHOT" "$GEOM" "$OUT" || exit 1
wl-copy -t image/png < "$OUT" 9>&-
ipc shotCopied "$OUT" 9>&-
