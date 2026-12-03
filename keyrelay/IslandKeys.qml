// Typing into the island while Keep focus is on (Home > Quick actions): hold the route key
// (Left Ctrl by default) and type, or double-tap it to latch. The Hyprland side is
// ~/.config/hypr/custom/island-type.lua; this arms it while the island is open and turns
// the keys it forwards into real key presses (KeyRelay). shell.qml loads this file with a
// Loader, so if the native module can't load, only this feature is off.
import QtQuick
import Quickshell
import Quickshell.Io
import "PanaceaKeys"

Item {
    id: keys
    property var sys
    property Item target
    readonly property bool armed: !!sys && sys.keepFocus && sys.holdOpen && !sys.chatFilePickerOpen
    readonly property bool routing: relay.routing
    readonly property bool latched: relay.latched
    readonly property string routeKey: (sys && sys.cfg.islandTypeKey) || "Control_L"

    KeyRelay {
        id: relay
        source: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/panacea-island-keys"
        target: keys.target
        active: keys.armed
    }

    // the keyboard as Hyprland has it now: layout, variant, options, the active layout; repeat
    Process {
        id: kbd
        command: ["sh", "-c", "hyprctl -j devices; echo '@@'; hyprctl -j getoption input:repeat_delay; echo '@@'; hyprctl -j getoption input:repeat_rate"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parts = text.split("@@");
                    var kb = JSON.parse(parts[0]).keyboards.filter(k => k.main)[0];
                    if (kb) {
                        relay.layout = kb.layout || "us"; relay.variant = kb.variant || ""; relay.options = kb.options || "";
                        relay.group = kb.active_layout_index || 0;
                    }
                    relay.repeatDelay = JSON.parse(parts[1]).int || 600;
                    relay.repeatRate = JSON.parse(parts[2]).int || 25;
                } catch (e) {}
                keys.send();
            }
        }
    }

    // a tab opened by its shortcut (Super+H/C/Z) latches typing to the island right away
    function send() {
        var code = relay.keycodeFor(keys.routeKey) || 37;
        var latch = keys.armed && keys.sys.islandLatchNext;
        if (latch) keys.sys.islandLatchNext = false;
        Quickshell.execDetached(["hyprctl", "eval", keys.armed ? "panaceaIsland.arm(true, " + code + ", " + latch + ")" : "panaceaIsland.arm(false)"]);
    }
    Connections {
        target: keys.sys
        function onIslandLatchNextChanged() {
            if (!keys.sys.islandLatchNext || !keys.armed || kbd.running) return;   // opening: send() does it
            keys.sys.islandLatchNext = false;
            Quickshell.execDetached(["hyprctl", "eval", "panaceaIsland.latch()"]);
        }
    }
    onArmedChanged: if (armed) kbd.running = true; else send()
    onRouteKeyChanged: if (armed) send()
    Component.onDestruction: Quickshell.execDetached(["hyprctl", "eval", "panaceaIsland.arm(false)"])
}
