#!/usr/bin/env bash
# Panacea's updater treats patched files as the owner's own edits: it puts the old
# patched copy back and leaves the new release beside it as <file>.panacea-new.
# For files our patchers own, take the new release and patch it again.
# update.sh runs this hook (panacea/custom/ survives updates). Safe to run twice.
set -u
P="$HOME/.config/panacea"
B="$HOME/.config/hypr/custom/bin"
bk="$HOME/.cache/panacea-backup/update-$(date +%Y%m%d-%H%M%S)"
cd "$P" || exit 1

adopted=0
while IFS= read -r new; do
    f="${new%.panacea-new*}"
    case "$f" in *.pristine|*.screens-base) continue ;; esac
    [ -f "$f" ] && grep -q 'panacea-local' "$f" || continue
    mkdir -p "$bk/$(dirname "$f")"
    cp -a "$f" "$bk/$f"
    for x in pristine screens-base; do
        [ -f "$f.$x" ] && mv "$f.$x" "$bk/$f.$x"
        for s in "$f.$x".panacea-new*; do [ -f "$s" ] && mv "$s" "$bk/$s"; done
    done
    cat "$new" > "$f"            # in place: Quickshell watches the inode
    mv "$new" "$bk/$new"
    adopted=$((adopted + 1))
done < <(find . -name '*.panacea-new*' -printf '%P\n' | sort -V)

failed=""
for p in portal vpn claude-tools chat auth lock vault screens motion; do
    [ -f "$B/$p-patch.py" ] || continue
    python3 -I "$B/$p-patch.py" || failed="$failed $p"
done
# a patched file must keep its original beside it, or the next patch version refuses it
for new in "$bk"/*.qml.panacea-new*; do
    [ -f "$new" ] || continue
    f="$(basename "${new%.panacea-new*}")"
    grep -q 'panacea-local portal patch' "$f" && [ ! -f "$f.pristine" ] && cp "$new" "$f.pristine"
done
[ -f "$B/app-icons.py" ] && python3 -I "$B/app-icons.py"   # Panacea reinstalls its launcher entries
echo "post-update: took $adopted new files${failed:+, failed:$failed}"
[ -n "$failed" ] && command -v notify-send >/dev/null && notify-send "Update" "Some island patches did not apply:$failed"
exit 0
