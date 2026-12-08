pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: pick one by looking at it. options: [{ id, text }]; `preview` draws one
// option (it gets `option` and `chosen`). value, picked(id).
RowLayout {
    id: pc
    property var sys
    readonly property var t: sys.pk
    property var options: []
    property string value: ""
    property Component preview
    property int previewH: 84
    signal picked(string id)
    Layout.fillWidth: true
    spacing: 12
    Repeater {
        model: pc.options
        delegate: ColumnLayout {
            id: opt
            required property var modelData
            readonly property bool chosen: modelData.id === pc.value
            Layout.fillWidth: true
            Layout.preferredWidth: 100
            spacing: 8
            PkSquircle {
                Layout.fillWidth: true
                implicitHeight: pc.previewH
                radius: pc.t.rControl
                scale: ma.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                Loader {
                    id: ld
                    anchors.fill: parent; anchors.margins: 3
                    opacity: opt.chosen ? 1 : ma.containsMouse ? 0.85 : 0.5
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    sourceComponent: pc.preview
                    onLoaded: { item.option = opt.modelData; item.chosen = Qt.binding(() => opt.chosen); }
                }
                PkSquircle {
                    anchors.fill: parent; radius: parent.radius
                    outlined: true; strokeWidth: opt.chosen ? 2 : 1; strokeColor: opt.chosen ? pc.t.fg : pc.t.stroke
                    Behavior on strokeColor { ColorAnimation { duration: 200 } }
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: if (!opt.chosen) pc.picked(opt.modelData.id) }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: opt.modelData.text; color: opt.chosen ? pc.t.fg : pc.t.muted
                font { family: pc.t.font; pixelSize: pc.t.tLabel; weight: opt.chosen ? Font.DemiBold : Font.Normal }
            }
        }
    }
}
