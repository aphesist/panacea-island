import QtQuick
import QtQuick.Layouts

// panacea-island settings: the Colour hero (SYSTEM.md 10, "one hero visualizer"): the Island page's PsScreen
// frame with the real island (charging, liquid in the accent) and a miniature Settings window that shows every
// accent touchpoint, plus the desktop workspace dots at top left (always there; the active pill turns accent
// only in Full). One scale for the whole virtual screen; everything reads the theme tokens, so it follows the
// rows below live (level and colour blend in OKLab).
Item {
    id: h
    property var sys
    readonly property var pk: sys.pk
    readonly property string fam: pk.font
    Layout.fillWidth: true
    implicitHeight: Math.round(width * 200 / 540)
    readonly property real sc: width / 1080
    component T: Text { color: h.pk.fg; font { family: h.fam; pixelSize: 13 } }
    PsScreen { sys: h.sys; anchors.fill: parent; implicitHeight: h.implicitHeight; round: h.pk.rSurface
      Item { id: vs; width: 1080; height: h.height / h.sc; scale: h.sc; transformOrigin: Item.TopLeft
        // window at real size, starts under the island (38 + 12), runs past the bottom (cropped)
        PkSquircle { x: 80; y: 50; width: 920; height: 520; radius: 12; color: "#d0101012"; outlined: true; strokeColor: h.pk.veil(0.10)
            Row { x: 16; y: 14; spacing: 8; Repeater { model: 3; Rectangle { width: 12; height: 12; radius: 6; color: h.pk.veil(0.22) } } }
            Repeater { model: [ { n: "General", i: "wifi" }, { n: "Appearance", i: "palette" }, { n: "Display", i: "monitor" }, { n: "Sound", i: "speaker-high" }, { n: "Network", i: "wifi" } ]
                Item { required property int index; required property var modelData; x: 12; y: 44 + index * 42; width: 200; height: 38
                    PkSquircle { anchors.fill: parent; radius: h.pk.rControl; color: index === 1 ? h.pk.selected : "transparent" }
                    PkIcon { sys: h.sys; x: 12; y: 9; name: modelData.i; filled: index === 1; size: 20; color: index === 1 ? h.pk.accentFull : h.pk.muted }
                    T { x: 44; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: index === 1 ? h.pk.fg : h.pk.soft; font { pixelSize: 13; weight: index === 1 ? Font.Bold : Font.Normal } } } }
            Rectangle { x: 224; y: 36; width: 1; height: 500; color: h.pk.divider }
            // tabs + badge
            T { x: 240; y: 20; text: "General"; color: h.pk.muted }
            T { x: 330; y: 20; text: "Colour"; font { pixelSize: 13; weight: Font.Bold } }
            Rectangle { x: 330; y: 46; width: 47; height: 3; radius: 1.5; color: h.pk.accentSubtle }
            T { x: 420; y: 20; text: "Inbox"; color: h.pk.muted }
            Rectangle { x: 420 + 48; y: 18; width: 20; height: 20; radius: 10; color: h.pk.accentOn
                T { anchors.centerIn: parent; text: "3"; color: h.pk.accentKnob; font { pixelSize: 12; weight: Font.Bold } } }
            Rectangle { x: 225; y: 56; width: 695; height: 1; color: h.pk.divider }
            // rows card (PkRow 44, rSurface 22, 6 inset)
            PkSquircle { x: 240; y: 72; width: 660; height: 144; radius: h.pk.rSurface; color: "#000000"; outlined: true; strokeColor: h.pk.stroke
                T { x: 20; y: 28 - implicitHeight / 2; text: "Dark mode"; font { pixelSize: 13; weight: Font.DemiBold } }
                PkSquircle { x: 660 - 20 - 46; y: 14; width: 46; height: 28; radius: 14; color: h.pk.accentOn
                    Rectangle { x: 21; y: 3; width: 22; height: 22; radius: 11; color: h.pk.accentKnob } }
                T { x: 20; y: 72 - implicitHeight / 2; text: "Brightness"; font { pixelSize: 13; weight: Font.DemiBold } }
                Item { x: 660 - 20 - 260; y: 62; width: 260; height: 20
                    Rectangle { y: 7; width: 260; height: 6; radius: 3; color: h.pk.track; Rectangle { width: 260 * 0.6; height: 6; radius: 3; color: h.pk.accentFull } }
                    Rectangle { x: 260 * 0.6 - 10; width: 20; height: 20; radius: 10; color: "#fff" } }
                T { x: 20; y: 116 - implicitHeight / 2; text: "Updating"; font { pixelSize: 13; weight: Font.DemiBold } }
                Rectangle { x: 660 - 20 - 260; y: 114; width: 260; height: 4; radius: 2; color: h.pk.track; Rectangle { width: 260 * 0.4; height: 4; radius: 2; color: h.pk.accentFull } } }
            // paragraph with link + selected text
            Row { x: 240; y: 232
                T { text: "Accent shows up in "; color: h.pk.soft }
                T { text: "links"; color: h.pk.accentSubtle; font { pixelSize: 13; underline: true } }
                T { text: ", and "; color: h.pk.soft }
                Rectangle { width: sp.implicitWidth; height: 20; y: -1; color: h.pk.selectionAccent; T { id: sp; anchors.verticalCenter: parent.verticalCenter; text: "selected text" } }
                T { text: " uses your highlight."; color: h.pk.soft } }
            // focused field + checkbox
            PkSquircle { x: 240; y: 262; width: 280; height: 38; radius: 19; color: h.pk.surface
                PkSquircle { anchors.fill: parent; radius: 19; outlined: true; strokeColor: h.pk.accentSubtle; strokeWidth: 2 }
                T { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "Panacea" }
                Rectangle { x: 18 + 7 * 7.8 + 3; y: 10; width: 2; height: 18; radius: 1; color: h.pk.accentSubtle } }
            PkSquircle { x: 544; y: 271; width: 20; height: 20; radius: 6; color: h.pk.accentFullOn
                PkIcon { sys: h.sys; anchors.centerIn: parent; name: "check"; size: 14; color: h.pk.onInk } }
            T { x: 572; y: 281 - implicitHeight / 2; text: "Sync"; color: h.pk.soft }
            // next group, cropped by the screen edge
            PkSquircle { x: 240; y: 322; width: 660; height: 100; radius: h.pk.rSurface; color: "#000000"; outlined: true; strokeColor: h.pk.stroke
                T { x: 20; y: 28 - implicitHeight / 2; text: "Reduce motion"; font { pixelSize: 13; weight: Font.DemiBold } }
                PkSquircle { x: 660 - 20 - 46; y: 14; width: 46; height: 28; radius: 14; color: h.pk.track
                    Rectangle { x: 3; y: 4; width: 20; height: 20; radius: 10; color: h.pk.muted } } }
        }
        // the real island at real size (notch, h 38, flare 12, R 19); charging: lead icon 20 on x 9, label x 38, trailing text edge W - 16
        PsIsle { sys: h.sys; floating: false; animate: false; w: 300; h: 38; round: 19; flare: 12
            PkCharge { anchors.fill: parent; on: true; still: true; level: 0.82; rBL: 19; rBR: 19; deepC: h.pk.chargeDeep; brightC: h.pk.chargeBright }
            PkIcon { sys: h.sys; x: 9; y: 9; name: "lightning"; filled: true; size: 20; color: h.pk.fg }
            T { x: 38; anchors.verticalCenter: parent.verticalCenter; text: "Charging"; font { pixelSize: 12; weight: Font.Bold } }
            T { x: 300 - 16 - implicitWidth; anchors.verticalCenter: parent.verticalCenter; text: "82%"; font { pixelSize: 12; weight: Font.Bold } } }
        Row {   // desktop workspace dots (the shell's top-left corner): visible at every level, the active pill is accent only in Full
            x: 28; y: 14; spacing: 10
            Repeater { model: 4; Rectangle { required property int index; width: index === 0 ? 32 : 12; height: 12; radius: 6; color: index === 0 ? h.pk.accentFull : h.pk.veil(0.45) } }
        }
      }
    }
}
