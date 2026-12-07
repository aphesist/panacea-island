pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland

// panacea-local screens patch (build 7): the power menu, round 2 "A" (screens-r2 power): five
// actions as glyph + label straight on black; the one under the cursor (mouse or arrows) gets
// the wash and a heavier outline; an armed action asks again, armed Power off is the one solid
// red tile. Same behaviour as Panacea's PowerView (first press arms, second runs; Lock and Log
// out run at once); written over it by screens-patch.py (original: PowerView.qml.screens-base).
Item {
    id: view
    property var sys
    readonly property var t: sys.pk

    implicitHeight: col.implicitHeight

    property int armed: -1
    // owner 2026-12-06: the confirm says how many apps are still open (distinct window classes)
    readonly property int openApps: {
        var all = Hyprland.toplevels ? Hyprland.toplevels.values : [], seen = {}, n = 0;
        for (var i = 0; i < all.length; i++) {
            var o = all[i].lastIpcObject, c = o && o["class"] ? o["class"] : ("w" + i);
            if (!seen[c]) { seen[c] = true; n++; }
        }
        return n;
    }
    property int current: 0

    Timer { id: disarm; interval: 4000; onTriggered: view.armed = -1 }

    readonly property var actions: view.sys.cfg.featLock ? view.allActions
                                 : view.allActions.filter(a => a.id !== "lock")
    readonly property var allActions: [
        { id: "sleep", icon: "moon", label: "Sleep",
          cmd: "systemctl suspend -i || systemctl suspend || loginctl suspend" },
        { id: "lock", instant: true, icon: "lock", label: "Lock",
          cmd: "$HOME/.config/panacea/scripts/lock.sh" },
        { id: "logout", instant: true, icon: "sign-out", label: "Log out",
          cmd: "if [ -n \"$NIRI_SOCKET\" ] || [ \"${XDG_CURRENT_DESKTOP,,}\" = \"niri\" ]; then "
             + "niri msg action quit --skip-confirmation; "
             + "else out=$(hyprctl dispatch 'hl.dsp.exit()' 2>&1); case \"$out\" in ok*) ;; *) hyprctl dispatch exit ;; esac; fi" },
        { id: "reboot", icon: "arrow-clockwise", label: "Restart",
          cmd: "systemctl reboot -i || systemctl reboot || loginctl reboot" },
        { id: "poweroff", icon: "power", label: "Power off", danger: true,
          cmd: "systemctl poweroff -i || systemctl poweroff || loginctl poweroff" }
    ]

    function trigger(i) {
        if (i < 0 || i >= actions.length) return;
        if (!actions[i].instant && view.armed !== i) {
            view.armed = i;
            view.current = i;
            disarm.restart();
            return;
        }
        disarm.stop();
        // through the shell root: this page (and a Process of its own) dies when the island closes
        view.sys.runDetached(actions[i].cmd);
        view.sys.collapse();
    }

    focus: true
    Keys.onEscapePressed: { if (view.armed >= 0) { view.armed = -1; disarm.stop(); } else view.sys.collapse(); }
    Keys.onReturnPressed: trigger(current)
    Keys.onEnterPressed: trigger(current)
    Keys.onLeftPressed:  if (current > 0) { current--; armed = -1 }
    Keys.onRightPressed: if (current < actions.length - 1) { current++; armed = -1 }
    Component.onCompleted: forceActiveFocus()

    Column {
        id: col
        width: parent.width
        spacing: view.t.s3

        PkHeader {
            sys: view.sys; width: parent.width
            title: view.armed >= 0 ? view.actions[view.armed].label + "?" : "Power"
            sub: view.armed >= 0 ? ((view.openApps > 0 && !view.actions[view.armed].instant ? (view.openApps === 1 ? "1 app is open · " : view.openApps + " apps are open · ") : "") + "Press again or Enter · Esc cancels") : "Arrows pick · Enter runs"
        }

        Row {
            width: parent.width
            spacing: view.t.gap
            Repeater {
                model: view.actions
                Item {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property bool isArmed: view.armed === index
                    readonly property bool isCurrent: view.current === index
                    readonly property bool red: isArmed && !!modelData.danger
                    width: (col.width - view.t.gap * (view.actions.length - 1)) / view.actions.length
                    height: 104

                    PkSquircle {
                        anchors.fill: parent
                        radius: view.t.rSurface
                        // red only for the armed destructive action; the cursor = the wash
                        color: tile.red ? view.t.accent
                             : tile.isCurrent || tile.isArmed ? view.t.surfaceHover : "transparent"
                        Behavior on color { ColorAnimation { duration: view.t.dFast } }
                        scale: btnMa.pressed ? 0.97 : 1
                        Behavior on scale { NumberAnimation { duration: view.t.dFast } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            PkIcon {
                                sys: view.sys; anchors.horizontalCenter: parent.horizontalCenter
                                name: tile.modelData.icon; size: view.t.iXl
                                active: tile.isCurrent && !tile.isArmed
                                filled: tile.isArmed
                                color: view.t.fg
                            }
                            Column {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tile.modelData.label
                                    color: tile.isCurrent || tile.isArmed ? view.t.fg : view.t.soft
                                    font { family: view.t.font; pixelSize: view.t.tLabel
                                           weight: tile.isCurrent || tile.isArmed ? Font.DemiBold : Font.Normal }
                                    Behavior on color { ColorAnimation { duration: view.t.dFast } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: tile.isArmed
                                    text: "again"
                                    color: tile.red ? view.t.soft : view.t.muted
                                    font { family: view.t.font; pixelSize: view.t.tCaption }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: btnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: { view.current = tile.index; view.forceActiveFocus() }
                        onClicked: view.trigger(tile.index)
                    }
                }
            }
        }
    }
}
