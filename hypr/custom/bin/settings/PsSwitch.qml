import QtQuick
import QtQuick.Layouts

// panacea-island settings: a short name and the switch. No paragraph under it.
RowLayout {
    id: row
    property var sys
    readonly property var t: sys.pk
    property string label: ""
    property bool on: false
    signal toggled(bool value)
    Layout.fillWidth: true
    spacing: 16
    Text {
        Layout.fillWidth: true
        text: row.label; color: row.t.fg; elide: Text.ElideRight
        opacity: row.enabled ? 1 : 0.4
        font { family: row.t.font; pixelSize: row.t.tBody }
    }
    PkToggle { sys: row.sys; tinted: true; on: row.on; enabled: row.enabled; onToggled: v => row.toggled(v) }
}
