pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-config settings kit: written by portal-patch.py over Panacea's own file (the original
// is kept as <name>.pristine). Same API as the original, drawn with the Pk kit (ui/DESIGN.md).
// One of a few: a label and the value as a pop-up menu (PkMenuSelect).
RowLayout {
    id: sel
    property var sys
    readonly property var t: sys.pk
    property string label: ""
    property var options: []          // [{id, text}]
    property string value: ""
    signal picked(string id)

    Layout.fillWidth: true
    spacing: 16

    Text {
        Layout.fillWidth: true
        text: sel.label; color: sel.t.fg; elide: Text.ElideRight
        font { family: sel.t.font; pixelSize: sel.t.tBody }
    }
    PkMenuSelect {   // a pop-up (ui/DESIGN.md "Choices"); was a segmented track
        sys: sel.sys
        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
        Layout.maximumWidth: 280
        options: sel.options
        value: sel.value
        onPicked: id => sel.picked(id)
    }
}
