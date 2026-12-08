import QtQuick

// Panacea kit - a key cap with an optional word after it (the overview's key row "← →  Choose",
// the Keys window): the cap is a real control surface (`control`, r = rNested(rControl) = 6: a plain
// Rectangle, G2 is invisible this small), its key in `soft` tCaption DemiBold, at least square;
// the word in `muted` tLabel. Not interactive: no hover.
// Use: Row { spacing: 20; PkKeyCap { sys: s; text: "esc"; label: "Close" } }
Item {
    id: kc
    property var sys
    readonly property var t: sys.pk
    property string text: ""
    property string label: ""
    property int capH: 22
    implicitHeight: capH
    implicitWidth: cap.width + (label !== "" ? 8 + word.implicitWidth : 0)
    PkSquircle {
        id: cap
        anchors.verticalCenter: parent.verticalCenter
        height: kc.capH
        width: Math.max(height, key.implicitWidth + 12)
        radius: kc.t.rNested(kc.t.rControl)
        color: kc.t.control
        Text {
            id: key
            anchors.centerIn: parent
            text: kc.text
            color: kc.t.soft
            font { family: kc.t.font; pixelSize: kc.t.tCaption; weight: Font.DemiBold }
        }
    }
    Text {
        id: word
        visible: kc.label !== ""
        x: cap.width + 8
        anchors.verticalCenter: parent.verticalCenter
        text: kc.label
        color: kc.t.muted
        font { family: kc.t.font; pixelSize: kc.t.tLabel }
    }
}
