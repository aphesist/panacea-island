<div align="center">

# panacea-island

**A redesigned island and shell, built on top of [Panacea Shell](https://github.com/EnsixD/Panacea)**

![Panacea](https://img.shields.io/badge/Panacea-1.0.24-18181b)
![Quickshell](https://img.shields.io/badge/Quickshell-0.3-ffffff)
![Update-safe](https://img.shields.io/badge/survives-Panacea_updates-888888)
![License](https://img.shields.io/badge/license-MIT-d71920)

[What it is](#what-it-is) · [Screens](#screens) · [Design kit](#the-pk-design-kit) · [Install](#install) · [How it survives updates](#how-it-survives-updates)

</div>

## What it is

Panacea puts a dynamic island at the top of the screen. This repo turns that island into the
centre of the system: one design language (black, white, greys, one red accent, JetBrains Mono,
Phosphor icons), one spring that every shape change follows, and the system's everyday tools
as island screens instead of separate windows.

It started as part of [panacea-config](https://github.com/aphesist/panacea-config) (the rest
of that machine's setup) and grew into its own thing.

## Screens

Everything below opens inside the island. The tabs on top (Home, Claude, Zen, and one naming
the page you're on) stay visible on every in-island page, so Home is always one click away.
A bell at the top right opens the notifications and shows a red dot while some are waiting;
power and settings sit beside it.

| Screen | What it does | Open it |
|---|---|---|
| **Home** | Dot-matrix clock, weather and tray icons; Wi-Fi, Bluetooth, VPN and Focus tiles; pill sliders for volume and brightness; a waveform media card; battery, recording, quick actions | click the island |
| **Notifications** | Every notification as one kind of card (app, time, title, text); Focus, Clear all | the bell, `ipc call pill notifications` |
| **Updates** | Pending repo and AUR updates (checked without root), what needs a restart, Arch news, package cache and orphans. Changes run in a terminal you see | Home, `ipc call pill updates` |
| **Logs** | The journal, newest first: levels, system or user, live, filter; ask Claude about a line | Home, `ipc call pill logs` |
| **Screen** | Screenshot an area, a window or the screen (with a delay), text from the screen (OCR), a colour picker, recording, recent shots | Home, `ipc call pill screen` |
| **Editor** | A plain-text editor that saves in place (configs reload), find, new file (+ or Ctrl+N), recent files; also an app for Open with | Home, `ipc call pill edit <path>` |
| **Startup apps** | Apps that open at login, each with a switch and a delay; the user services that start with the session | Settings, `ipc call pill startup` |
| **Open with** | Apps asking "open this with…?" get an island page (suggested apps, any app, "always use it") instead of GTK's dialog | automatic (AppChooser portal) |
| **File picker** | Every app's Open/Save dialog and the chat's paperclip morph the island into its file manager in picker mode | automatic (FileChooser portal) |
| **Task manager** | Process tree with icons and End task; this machine's hardware with live charts; services | `ipc call pill tasks` |
| **Calculator** | Type or click; the result shows live, = keeps it, click it to copy. Brackets, %, powers, history | `ipc call pill calc`, the app launcher |
| **Discord** | While you're in a Vesktop voice call: a Discord tab beside Home/Claude/Zen (mute, deafen, noise suppression, leave; everyone in the call with a ring while they talk, a volume and a mute for you per person) and a click-through overlay of who's talking in the top-right corner. Settings > Discord. Needs `--remote-debugging-port=9223` in `~/.config/vesktop-flags.conf` (local-only; `discord-bridge.mjs` reads Vencord's stores through it) | automatic, `ipc call pill discord` / `discordMute` / `discordDeafen` / `discordLeave` |
| **Bots** | Your [boopis](https://github.com/aphesist/boopis) bots: a Bots tab (one bot at a time, its orb2 face spinning round into the next bot; tap the waves or just type to write to it; its chat with tool steps and approvals; the team room), the collapsed island while a bot works or needs you, growing into its reply or approval card. Settings > Bots. `boopis-bridge.mjs` talks to boopis 0.1.9+'s Local API (turn it on in boopis: Settings, Local API) and, for room logs and Stop, its gateway; faces are orb2 frames recorded by `tools/orb-frames` | automatic, `ipc call pill bots` / `botsNext` / `botsPrev` / `botsSay <text>` / `botsApprove once\|deny` |
| **Battery** | Charge, health, draw, charge limit; the power mode and what it actually does (below) | Home |
| **Settings** | A new frame (search, groups, sub-pages) and every settings control redrawn with the kit | the gear |

`ipc call pill` is short for `qs -p ~/.config/panacea ipc call pill`.

`panacea-ctl` (`bin/`, installed to `~/.local/bin`) drives the desktop from one command, for you
or for the island's Claude: windows (focus, close, workspaces, open apps), typing and keys
(wtype), media players (MPRIS), volume and mic (PipeWire), Discord voice (status, mute, deafen,
leave, per-person volume), the island's IPC, notifications, and any app's buttons and fields
through AT-SPI (`a11y on` first; off by default). `panacea-ctl help` lists it all; `--json` for scripts.

The main screens are also apps in the launcher (Task Manager, Files, Text Editor, Calculator, Image Viewer,
Updates, Logs, Screen Capture, Settings), each with an icon from one family in `icons/`
(`make-icons.py` redraws them from the Phosphor font).

### Power modes that do something

TLP already sets the processor and Samsung's firmware profile (which also sets the fans: the
firmware gives no direct fan control). `panacea/scripts/custom/power-mode.sh` adds the rest
whenever the mode changes:

- **Saver** drops the internal OLED to 60 Hz (a switch on the Battery page turns that off).
- **Performance** turns on NVIDIA Dynamic Boost (`nvidia-powerd`); the other modes turn it off,
  so the GPU can sleep. This needs the polkit rule in `system/polkit/` (the installer offers it).

### Tabs that slide

<img src="docs/img/tabs.gif" width="400" alt="The island switching between Home and the Claude chat, then the model selector sliding between Opus, Sonnet and Haiku">

### Activity glow

A thin light runs along the island's outline while something works: Claude's orange while it
thinks, white while the VPN connects, any agent's own colours
(`panacea-glow start <name> "#hex,#hex"`, or `panacea-glow run <name> "#hex" -- <command>`).
Settings → Motion → *Activity glow*.

<img src="docs/img/glow.gif" width="680" alt="The collapsed island with a thin glow running along its edge">

### Notch or Dynamic island

Settings → Island → *Style*. **Notch** (the default) is Panacea's island: glued to the top edge,
flared into it. **Dynamic island** floats below the edge as a pure black pill, rounded in every
state, with no outline or shadow. Its options:

- *Gap from the top*: steps of 5 px, which land on whole device pixels at scale 1.6. Default 10.
- *Pill height*: default 40.
- *Corner radius when open*: default 32.
- *Dynamic island motion* (on by default): a little overshoot, the pill stretching sideways
  before it drops, content blurring and scaling in.
- *Split left and right*: see below.

*Windows leave room* (both styles) keeps windows below the collapsed island. In the floating style
that means the gap plus the pill. Turn it off and windows run to the top edge, under the island.
A strip from the screen edge down to the floating pill hovers and clicks like the pill, so throwing
the pointer at the top still opens it.

**Split.** Live activities belong to one side of the screen. Media, mpv, a recording and a Discord
call sit on the left (you); bots sit on the right (the agents). With *Side of an activity: Its
window* (the default), an activity whose app has a window on this screen's desktop follows that
window's side instead. When both sides have one, the island divides like a cell: a waist pinches
in the middle, the halves stretch apart and let go. When the island opens, or one side goes quiet,
the halves merge back. Several activities on one side take turns in that half, with dots to say
how many. Clicking a half opens its page. Floating style only: the notch stays one piece.

### Keep focus: the island as an overlay

Home → Quick actions → **Keep focus**. The island stops taking the keyboard, so using it never
pulls focus from the app you're in: the caret keeps blinking in the app's text box while you
click around the island, and the open island becomes an overlay. Only the island takes the
pointer; the app around it still scrolls and clicks. Clicking outside no longer closes it, so
the top-right row gets a close button.

To type into the island, **hold Left Ctrl** and type: the keys go to the island and the app gets
none of them, not even Ctrl shortcuts. Let go and you're typing in the app again. **Double-tap
Ctrl** to latch (type without holding); Esc, Enter or another tap ends it. A small tag under the
island says when keys are going to it. Accents, dead keys and Shift work with your layout. The
island's own Ctrl shortcuts become **Ctrl+Alt+key**. **Ctrl+Esc** closes the island. The key is a
choice in Settings → Island: Left Ctrl, Right Ctrl, Caps Lock or Menu.

**Tab shortcuts:** Super+H Home, Super+C Claude, Super+Z Zen. The same shortcut opens its
tab, switches to it from another, or closes it, with or without Keep focus. With Keep focus
on, a tab opened this way already takes your typing (as if you'd double-tapped Ctrl), and Super
shortcuts keep working while you type. **Super+Up/Down** scroll the open island while Keep
focus is on (they move window focus otherwise).

How: `hypr/custom/island-type.lua` uses Hyprland's Lua key event and an `island` submap that
swallows keys only while you hold the key. `keyrelay/` is a small Qt module (KeyRelay) that types
them into the island as real key presses. `keyrelay/focus-test.html` is a test page showing
whether a browser window still has focus and what keys it gets. If anything sticks:
Super+Shift+Esc.

**Ctrl+Print** takes a screenshot the same way, and the app you're in notices nothing: not the
keyboard, not even the pointer leaving. Print picks its region on slurp's overlay, which takes
both. This one shows the frozen frame on a layer the pointer passes through, and Hyprland's
`shot` submap takes the clicks with binds. Drag a box, click for that whole screen, right-click
or Esc to cancel. It lands in the clipboard and `~/Pictures/Screenshots`.

### Task manager

<img src="docs/img/tasks.gif" width="820" alt="The task manager: the process tree with app icons, the Performance tab with CPU chart and thread bars, the Services list">

### One file picker, inside the island

<img src="docs/img/picker.png" width="860" alt="Panacea's file manager in picker mode inside the island, with Cancel and Open buttons">

## The Pk design kit

`hypr/custom/ui/` holds the kit every screen is built from; [DESIGN.md](hypr/custom/ui/DESIGN.md)
is the rulebook (tokens, morphing, components, how to build a page).

- **PkTheme**: colours, radii (derived from the island's own radius), type sizes, icon fonts, motion times.
- **PkMorph**: a critically damped spring stepped every frame (it keeps its velocity when the
  target moves mid-flight). The island's width, height and every corner follow it, so a page
  change is one continuous shape, never a jump.
- Components: `PkText`, `PkIcon`, `PkCard`, `PkTile`, `PkVSlider`, `PkSlider`, `PkToggle`,
  `PkButton`, `PkTextButton`, `PkIconButton`, `PkMenuSelect`, `PkPictureChoice`, `PkChip`, `PkSearch`, `PkField`, `PkHeader`,
  `PkSection`, `PkRow`, `PkDotBar`, `PkRoundImage`, `PkNotifCard`.
- `ui/settings/`: Panacea's settings building blocks (`SetToggle`, `SetSlider`, `SetPick`…)
  redrawn with the kit, same API, so every settings page follows without being touched.

## Install

Panacea must already be installed.

```
git clone https://github.com/aphesist/panacea-island
cd panacea-island
bash install.sh
```

The shell reloads by itself. Optional:

- **Startup apps** run from `~/.config/panacea/scripts/custom/startup-apps.py`, once per session:
  call it from `hypr/custom/autostart.lua` inside `hl.on("hyprland.start", ...)`.
- **Task manager** shortcut: bind `qs -p ~/.config/panacea ipc call pill tasks`
  (panacea-config uses Super+Shift+Esc).
- The island chat → Claude is [panacea-claude-bridge](https://github.com/aphesist/panacea-claude-bridge).

## How it survives updates

Panacea keeps `hypr/custom/` and `panacea/scripts/custom/` across updates, and everything new
lives there. The Panacea files that must change (`shell.qml`, `FilesView.qml`, the settings
pages and their building blocks) are patched by `hypr/custom/bin/portal-patch.py`:

- it applies its changes to a saved `.pristine` copy of each file, all or nothing, and
  writes in place (Quickshell only reloads a file edited in place);
- `panacea-portal-patch.path` watches those files and re-runs it whenever an update replaces one;
- if an anchor it needs has moved, it changes nothing and says which, and Panacea keeps working
  as shipped.

To undo: `systemctl --user disable --now panacea-portal-patch.path`, then copy each
`~/.config/panacea/*.pristine` back over its file.

## Credits

Built on [Panacea Shell](https://github.com/EnsixD/Panacea) (MIT), which provides the island,
the shell around it and much of what it controls. Icons: [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons)
(Microsoft, MIT; `fonts/fluent/LICENSE`); brand marks (Discord, Claude, Zen, Telegram, Spotify, Firefox, Mullvad,
GitHub, YouTube): [Simple Icons](https://simpleicons.org) (CC0; `hypr/custom/ui/tools/brands/LICENSE`; the marks are
trademarks of their owners), baked by `hypr/custom/ui/tools/bake-brands.py`; the remaining brand glyphs (Apple, Linux,
Windows) and the app icons in `icons/`: [Phosphor](https://phosphoricons.com) (MIT).
