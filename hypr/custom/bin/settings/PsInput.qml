pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// panacea-island settings: pointer and keyboard - the pointer glides at the speed you set; your layouts
// show as keys.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    property bool applied: false

    PsGroup {
        sys: page.sys
        title: "Pointer"
        Item {
            id: pad
            Layout.fillWidth: true
            implicitHeight: 66
            property real p: 0
            readonly property real lap: 1100 * Math.pow(2.4, -page.cfg.mouseSens)
            FrameAnimation { running: page.visible && !page.sys.noMotion; onTriggered: pad.p = (pad.p + Math.min(frameTime, 0.05) * 1000 / pad.lap) % 1 }
            function at(q) { var e = page.cfg.mouseRaw ? 0.5 - Math.abs(q - 0.5) : (1 - Math.cos(q * 2 * Math.PI)) / 4; return 8 + e * 2 * (width - 40); }
            Rectangle { x: 14; width: parent.width - 28; height: 1; y: 44; color: page.t.veil(0.1) }
            Repeater {   // a short tail
                model: 5
                Rectangle { required property int index; width: 6; height: 6; radius: 3; color: "white"; opacity: 0.3 - index * 0.055
                            y: 24; x: pad.at((pad.p - (index + 1) * 0.022 + 1) % 1) + 4 }
            }
            PkIcon { sys: page.sys; name: "cursor"; filled: true; size: 22; color: "white"; y: 18; x: pad.at(pad.p) }
        }
        SetSlider { sys: page.sys; label: "Speed"; from: -1; to: 1; step: 0.05; value: page.cfg.mouseSens
                    valueText: (page.cfg.mouseSens > 0 ? "+" : "") + Number(page.cfg.mouseSens).toFixed(2)
                    onMoved: v => { page.sys.cfg.mouseSens = v; page.sys.applyInput(); } }
        PsSwitch { sys: page.sys; label: "No acceleration"; on: page.cfg.mouseRaw; onToggled: v => { page.sys.cfg.mouseRaw = v; page.sys.applyInput(); } }
    }

    PsGroup {
        sys: page.sys
        title: "Keyboard"
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8
            Repeater {
                model: String(layouts.text || "us").split(",").filter(s => s.trim().length)
                PkSquircle {
                    id: key
                    required property string modelData
                    required property int index
                    width: 52; height: 46; radius: page.t.rControl; color: "transparent"
                    strokeWidth: 1; outlined: true; strokeColor: page.t.veil(index === 0 ? 0.4 : 0.15)
                    scale: 0.6
                    Component.onCompleted: scale = 1
                    Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutBack } }
                    Text { anchors.centerIn: parent; text: key.modelData.trim().toUpperCase(); color: key.index === 0 ? "white" : page.t.muted
                           font { family: page.t.font; pixelSize: page.t.tBody; weight: Font.Bold } }
                }
            }
        }
        PkField { id: layouts; sys: page.sys; Layout.fillWidth: true; placeholder: "Layouts, e.g. us,br"
                  Component.onCompleted: text = page.cfg.keyboardLayouts; onAccepted: page.apply() }
        PkField { id: variants; sys: page.sys; Layout.fillWidth: true; placeholder: "Variants, e.g. intl"
                  Component.onCompleted: text = page.cfg.keyboardVariants; onAccepted: page.apply() }
        PkField { id: options; sys: page.sys; Layout.fillWidth: true; placeholder: "Options, e.g. grp:alt_shift_toggle"
                  Component.onCompleted: text = page.cfg.keyboardOptions; onAccepted: page.apply() }
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; font { family: page.t.font; pixelSize: page.t.tCaption }
                   color: page.sys.keyboardInputError.length ? page.t.accentText : page.t.muted
                   text: page.sys.keyboardInputError.length ? page.sys.keyboardInputError : page.applied ? "Applied" : "" }
            SetButton { sys: page.sys; text: "Apply"; onClicked: page.apply() }
        }
    }
    function apply() { page.applied = page.sys.applyKeyboardLayouts(layouts.text, variants.text, options.text); }
}
