#!/usr/bin/env bash
# Install panacea-island on top of Panacea. Run as YOUR USER:
#     bash install.sh
# Everything lands in folders Panacea keeps across updates (hypr/custom, panacea/scripts/custom).
# The Panacea files that change (shell.qml, FilesView.qml, the settings) are patched in place by
# hypr/custom/bin/portal-patch.py, which keeps .pristine copies and re-runs itself (a systemd path
# unit) whenever a Panacea update replaces one of them.
# Files that already exist are backed up to ~/.local/state/panacea-island/backup-<time>/.
set -euo pipefail
[ "$(id -u)" -ne 0 ] || { echo "run as your user, not root"; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
BK="$HOME/.local/state/panacea-island/backup-$(date +%Y%m%d-%H%M%S)"
say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
[ -d "$CFG/panacea" ] || { echo "Panacea not found in $CFG/panacea - install Panacea first"; exit 1; }

put() {   # put <repo path> <destination>
    local src="$HERE/$1" dst="$2"
    if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
        mkdir -p "$BK/$(dirname "${dst#$HOME/}")"; cp -a "$dst" "$BK/${dst#$HOME/}"
    fi
    install -Dm"$( [ -x "$src" ] && echo 755 || echo 644 )" "$src" "$dst"
}

say "Island views, the Pk design kit and the patcher (hypr/custom)"
while IFS= read -r f; do put "${f#$HERE/}" "$CFG/${f#$HERE/}"; done < <(find "$HERE/hypr/custom/bin" "$HERE/hypr/custom/ui" -type f)
[ -e "$CFG/hypr/custom/startup-apps.json" ] || put hypr/custom/startup-apps.json "$CFG/hypr/custom/startup-apps.json"   # your list, never overwritten

say "Keep focus: typing into the island without taking focus from the app (Hyprland side + KeyRelay)"
put hypr/custom/island-type.lua "$CFG/hypr/custom/island-type.lua"
grep -q 'custom.island-type' "$CFG/hypr/custom/init.lua" 2>/dev/null \
    || echo 'require("custom.island-type")   -- typing into the island with Keep focus on (inert until the shell arms it)' >> "$CFG/hypr/custom/init.lua"
put hypr/custom/island-cards.lua "$CFG/hypr/custom/island-cards.lua"   # Super + drag moves the island's cards
grep -q 'custom.island-cards' "$CFG/hypr/custom/init.lua" 2>/dev/null \
    || echo 'require("custom.island-cards")  -- lends Super + drag to the island while the pointer is on a card' >> "$CFG/hypr/custom/init.lua"
put hypr/custom/quiet-shot.lua "$CFG/hypr/custom/quiet-shot.lua"   # Ctrl+Print: a screenshot that leaves the app focused
grep -q 'custom.quiet-shot' "$CFG/hypr/custom/init.lua" 2>/dev/null \
    || echo 'require("custom.quiet-shot")    -- Ctrl+Print: a screenshot that leaves the app focused' >> "$CFG/hypr/custom/init.lua"
bash "$HERE/keyrelay/install.sh" >/dev/null 2>&1 && echo "  KeyRelay built" \
    || echo "  KeyRelay not built (needs cmake, qt6-declarative, libxkbcommon): Keep focus works, typing into the island doesn't"

say "Icon fonts (Fluent UI System Icons, MIT; Phosphor, MIT, for the brand marks)"
for f in "$HERE"/fonts/fluent/*; do put "${f#$HERE/}" "$DATA/fonts/fluent/$(basename "$f")"; done
for f in "$HERE"/fonts/phosphor/*; do put "${f#$HERE/}" "$DATA/fonts/phosphor/$(basename "$f")"; done
fc-cache -f "$DATA/fonts" >/dev/null 2>&1 || true

say "Helper scripts (panacea/scripts/custom)"
for f in "$HERE"/panacea/scripts/custom/*; do put "${f#$HERE/}" "$CFG/${f#$HERE/}"; done

say "Bot faces for the Bots tab (orb2 frames, ~/.local/share/panacea-island/orbs)"
mkdir -p "$DATA/panacea-island/orbs"
tar -C "$DATA/panacea-island/orbs" -xJf "$HERE/data/orbs.tar.xz"
say "Grok's avatar clips (~/.local/share/panacea-private/grok-clips.json, read by GrokData.qml)"
put data/grok-clips.json "$DATA/panacea-private/grok-clips.json"
command -v node >/dev/null || echo "  note: the Bots tab's link to boopis needs Node.js (pacman -S nodejs)"

say "panacea-island command (~/.local/bin): what the launchers and file links call"
put bin/panacea-island "$HOME/.local/bin/panacea-island"
put bin/panacea-ctl "$HOME/.local/bin/panacea-ctl"   # drive the desktop: windows, media, Discord, the island, app controls
put hypr/custom/bin/post-update.sh "$CFG/panacea/custom/post-update.sh"   # re-patches after a Panacea update

say "The island's screens as apps in the launcher, with their icons; they replace Panacea's broken launchers"
for f in "$HERE"/applications/*.desktop; do put "${f#$HERE/}" "$DATA/applications/$(basename "$f")"; done
# Panacea's own launchers (panacea-files/-text/-media) call `qs -c <path>`, which never opens
# anything: these entries replace them, and take over the file types they were the default for.
for old in files:explorer text:editor media:viewer; do
    o="panacea-${old%%:*}.desktop"; n="panacea-${old#*:}.desktop"
    while read -r m; do xdg-mime default "$n" "$m"; done < <(grep -h "=$o" "$CFG/mimeapps.list" 2>/dev/null | cut -d= -f1)
    rm -f "$DATA/applications/$o"
done
for f in "$HERE"/icons/*.svg; do put "${f#$HERE/}" "$DATA/icons/hicolor/scalable/apps/$(basename "$f")"; done
gtk-update-icon-cache -qtf "$DATA/icons/hicolor" 2>/dev/null || true
update-desktop-database "$DATA/applications" 2>/dev/null || true

say "Portal backend: the island's file picker and Open with for every app"
put portal/panacea.portal "$DATA/xdg-desktop-portal/portals/panacea.portal"
put portal/org.freedesktop.impl.portal.desktop.panacea.service "$DATA/dbus-1/services/org.freedesktop.impl.portal.desktop.panacea.service"
put portal/hyprland-portals.conf "$CFG/xdg-desktop-portal/hyprland-portals.conf"

say "systemd user units (portal backend, re-patching shell.qml and vault.sh after Panacea updates)"
for f in "$HERE"/systemd/user/*; do put "${f#$HERE/}" "$CFG/systemd/user/$(basename "$f")"; done
systemctl --user daemon-reload
systemctl --user enable --now panacea-portal-patch.path
systemctl --user enable --now panacea-vault-patch.path   # re-hooks vault.sh into the Proton Pass bridge after Panacea updates
systemctl --user enable --now panacea-screens-patch.path   # re-applies the round-2 screens to Panacea's views after updates
python3 -I "$CFG/hypr/custom/bin/motion-patch.py" || true
systemctl --user enable --now panacea-motion-patch.path   # Apple springs and the shaders, re-applied after updates
python3 -I "$CFG/hypr/custom/bin/app-icons.py" || true   # one icon shape for every app (--undo to revert)
systemctl --user enable --now panacea-app-icons.path panacea-app-icons.timer

say "Patching Panacea"
python3 -I "$CFG/hypr/custom/bin/portal-patch.py" || echo "  patch skipped (see the message above) - Panacea stays as it was"
python3 -I "$CFG/hypr/custom/bin/vault-patch.py" || echo "  vault hook skipped: the vault stays local, without Proton Pass"
python3 -I "$CFG/hypr/custom/bin/screens-patch.py" || echo "  screens patch partly skipped (see above) - those views stay as Panacea ships them"
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
systemctl --user restart panacea-portal.service 2>/dev/null || true
systemctl --user try-restart xdg-desktop-portal || true

if systemctl cat nvidia-powerd.service >/dev/null 2>&1 && [ ! -e /etc/polkit-1/rules.d/50-panacea-nvidia-powerd.rules ]; then
    say "NVIDIA Dynamic Boost per power mode (optional, asks for your password once)"
    echo "  Performance turns on nvidia-powerd, the other modes turn it off. A polkit rule lets"
    echo "  wheel users start/stop that one service without a password."
    read -rp "  Install the rule now? [y/N] " a || a=
    [ "${a,,}" = y ] && pkexec install -Dm644 "$HERE/system/polkit/50-panacea-nvidia-powerd.rules" \
        /etc/polkit-1/rules.d/50-panacea-nvidia-powerd.rules || echo "  skipped: power modes still work, without Dynamic Boost"
fi

if ls /sys/class/power_supply/BAT*/charge_control_end_threshold >/dev/null 2>&1 && [ ! -e /etc/udev/rules.d/90-panacea-charge-limit.rules ]; then
    say "Battery charge limit without a password (optional, asks for your password once)"
    echo "  Settings > System > Battery sets where charging stops. A udev rule lets wheel users"
    echo "  write that one setting; without it the island asks for your password each time."
    read -rp "  Install the rule now? [y/N] " a || a=
    [ "${a,,}" = y ] && pkexec sh -c "install -Dm644 '$HERE/system/udev/90-panacea-charge-limit.rules' /etc/udev/rules.d/90-panacea-charge-limit.rules && udevadm control --reload && udevadm trigger --action=change --subsystem-match=power_supply" \
        || echo "  skipped: the setting still works, with a password prompt"
fi

# ---- AppImages like on macOS / Windows: double-click -> Install or Run once; `appimage-install FILE`
mkdir -p "$HOME/.local/bin" "$HOME/.local/share/mime/packages" "$HOME/.local/share/applications"
install -m755 "$HERE/appimage/appimage-install" "$HERE/appimage/appimage-open" "$HOME/.local/bin/"
cp "$HERE/appimage/appimage.xml" "$HOME/.local/share/mime/packages/" && update-mime-database "$HOME/.local/share/mime" >/dev/null 2>&1
cp "$HERE/appimage/appimage-open.desktop" "$HOME/.local/share/applications/" && update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1
xdg-mime default appimage-open.desktop application/vnd.appimage

echo
[ -d "$BK" ] && echo "Backups of replaced files: $BK"
cat <<'EOF'
Done. The shell reloads by itself. Optional, once:
  - startup apps: run ~/.config/panacea/scripts/custom/startup-apps.py once per session,
    e.g. from hypr/custom/autostart.lua inside hl.on("hyprland.start", ...)
  - task manager shortcut: bind `qs -p ~/.config/panacea ipc call pill tasks` (e.g. Super+Shift+Esc)
EOF
