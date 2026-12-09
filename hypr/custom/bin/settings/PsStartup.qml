pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// panacea-island settings: Open at login (redo). The apps opened at login (hypr/custom/startup-apps.json, run by
// scripts/custom/startup-apps.py): switch each on or off, delay it (Now / 5 / 15 / 30 s), add from the installed
// apps, remove. Below, read-only: the background services that start with the session. Same file, same shape.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    Layout.fillWidth: true
    spacing: 22

    property var apps: []
    property bool adding: false
    property var services: []
    readonly property var delays: [0, 5, 15, 30]

    Component.onCompleted: {
        store.reload(); svc.running = true;
    }
    function save(list) { page.apps = list; store.setText(JSON.stringify({ apps: list }, null, 2) + "\n"); }
    function set(i, key, value) { var l = page.apps.slice(); l[i] = Object.assign({}, l[i]); l[i][key] = value; page.save(l); }
    function add(e) {
        if (page.apps.some(a => a.id === e.id + ".desktop" || a.id === e.id)) { page.adding = false; return; }
        var id = String(e.id).endsWith(".desktop") ? e.id : e.id + ".desktop";
        page.save(page.apps.concat([{ id: id, name: e.name, icon: e.icon, exec: e.execString, on: true, delay: 0 }]));
        page.adding = false; search.text = "";
    }
    function iconFor(name) { return name ? Quickshell.iconPath(name, true) : ""; }

    FileView {
        id: store
        path: Quickshell.env("HOME") + "/.config/hypr/custom/startup-apps.json"
        printErrors: false
        onLoaded: { try { page.apps = JSON.parse(text()).apps || []; } catch (e) { page.apps = []; } }
        onLoadFailed: page.apps = []
    }
    Process {
        id: svc
        command: ["sh", "-c", "for u in $(systemctl --user list-unit-files --state=enabled --type=service --no-legend | cut -d' ' -f1); do printf '%s\\t%s\\n' \"$u\" \"$(systemctl --user show -p Description --value \"$u\")\"; done"]
        stdout: StdioCollector {
            onStreamFinished: page.services = text.split("\n").filter(l => l).map(l => { var p = l.split("\t"); return { unit: p[0], desc: p[1] || p[0] }; })
        }
    }

    component Hair: Rectangle { Layout.fillWidth: true; height: 1; color: page.t.divider }
    component AppIcon: Item {   // the app's own icon, concentric in a round tile; a glyph when it has none
        property string src; property string fallback: "app-window"
        width: 28; height: 28
        Image { visible: src !== ""; anchors.fill: parent; source: src; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit }
        PkIcon { visible: src === ""; sys: page.sys; anchors.centerIn: parent; name: parent.fallback; size: page.t.iMd; color: page.t.muted }
    }

    PsGroup {
        sys: page.sys
        title: "Opens at login"
        spacing2: 0
        Text {
            visible: page.apps.length === 0 && !page.adding; Layout.fillWidth: true; Layout.bottomMargin: 6
            text: "Nothing opens at login yet"; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tBody }
        }
        Repeater {
            model: page.apps
            delegate: ColumnLayout {
                id: ar
                required property var modelData
                required property int index
                Layout.fillWidth: true; spacing: 0
                Hair { visible: ar.index > 0 }
                Item {
                    Layout.fillWidth: true; implicitHeight: 54
                    opacity: ar.modelData.on ? 1 : 0.5
                    AppIcon { src: page.iconFor(ar.modelData.icon); anchors.verticalCenter: parent.verticalCenter }
                    Text { x: 42; width: parent.width - 42 - 230; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                           text: ar.modelData.name || ar.modelData.id; color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tBody } }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                        PkMenuSelect {   // when: plain text with the chevrons, no pill
                            sys: page.sys; anchors.verticalCenter: parent.verticalCenter; visible: ar.modelData.on
                            options: [{ id: "0", text: "At login" }, { id: "5", text: "After 5 s" }, { id: "15", text: "After 15 s" }, { id: "30", text: "After 30 s" }]
                            value: String(ar.modelData.delay || 0)
                            onPicked: id => page.set(ar.index, "delay", Number(id))
                        }
                        PkToggle { sys: page.sys; tinted: true; anchors.verticalCenter: parent.verticalCenter; on: !!ar.modelData.on
                                   onToggled: v => page.set(ar.index, "on", v) }
                        PkIconButton { sys: page.sys; anchors.verticalCenter: parent.verticalCenter; icon: "x"; size: 14
                                       onClicked: page.save(page.apps.filter((a, i) => i !== ar.index)) }
                    }
                }
            }
        }
        Hair { visible: page.apps.length > 0 }
        Item {
            visible: !page.adding; Layout.fillWidth: true; implicitHeight: 44
            Row { anchors.verticalCenter: parent.verticalCenter; spacing: 10
                PkIcon { sys: page.sys; name: "plus"; size: page.t.iSm; color: page.t.soft; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Add an app"; color: page.t.soft; font { family: page.t.font; pixelSize: page.t.tBody }
                       anchors.verticalCenter: parent.verticalCenter } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { page.adding = true; search.input.forceActiveFocus(); } }
        }
        // the installed apps, filtered as you type
        ColumnLayout {
            Layout.fillWidth: true; spacing: 6; visible: page.adding
            PkSearch { id: search; sys: page.sys; tinted: true; Layout.fillWidth: true; placeholder: "Find an app to add"
                       onAccepted: if (picks.count > 0) page.add(picks.itemAt(0).modelData)
                       Keys.onEscapePressed: page.adding = false }
            Repeater {
                id: picks
                model: {
                    var q = search.text.toLowerCase(), all = DesktopEntries.applications ? DesktopEntries.applications.values : [];
                    var out = [];
                    for (var i = 0; i < all.length && out.length < 6; i++) {
                        var a = all[i];
                        if (!a || a.noDisplay) continue;
                        if (!q || String(a.name).toLowerCase().indexOf(q) >= 0 || String(a.genericName || "").toLowerCase().indexOf(q) >= 0) out.push(a);
                    }
                    return out;
                }
                delegate: Item {
                    id: pr
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 44
                    PkHoverWash { sys: page.sys; radius: page.t.rControl; hovered: pma.containsMouse }
                    AppIcon { x: 8; src: page.iconFor(pr.modelData.icon); anchors.verticalCenter: parent.verticalCenter }
                    Column { x: 50; anchors.verticalCenter: parent.verticalCenter
                        Text { text: pr.modelData.name; color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tBody } }
                        Text { visible: text !== ""; text: pr.modelData.genericName || pr.modelData.comment || ""; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } } }
                    PkIcon { sys: page.sys; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; name: "plus"; size: page.t.iSm; color: page.t.muted }
                    MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.add(pr.modelData) }
                }
            }
            PkTextButton { sys: page.sys; text: "Cancel"; onClicked: page.adding = false }
        }
    }

    PsGroup {
        sys: page.sys
        visible: page.services.length > 0
        title: "Also starts with your session"
        spacing2: 0
        Repeater {
            model: page.services
            delegate: ColumnLayout {
                id: sr
                required property var modelData
                required property int index
                Layout.fillWidth: true; spacing: 0
                Hair { visible: sr.index > 0 }
                Item {
                    Layout.fillWidth: true; implicitHeight: 48
                    PkIcon { sys: page.sys; x: 0; anchors.verticalCenter: parent.verticalCenter; name: "gear-six"; size: page.t.iMd; filled: true; color: page.t.muted }
                    Text { x: 42; width: parent.width - 42 - 200; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                           text: sr.modelData.desc; color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tBody } }
                    Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: sr.modelData.unit
                           color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
                }
            }
        }
    }
    Text {
        Layout.fillWidth: true; Layout.leftMargin: 4; wrapMode: Text.WordWrap; visible: page.services.length > 0
        text: "Background services. Change these in a terminal: systemctl --user disable <name>."
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }
}
