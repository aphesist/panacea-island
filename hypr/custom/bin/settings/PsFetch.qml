import QtQuick
import QtQuick.Layouts

// panacea-island settings: the machine at a glance, as the hero of the System page (same model as the Colour /
// Display heroes): your wallpaper, the real island at the top, and a foot terminal that has just run `fastfetch`.
// The window is what Hyprland draws here - black (the terminal's own opacity), rounded, no title bar - at real
// size on a 1080-wide screen, cropped to the frame and scaled with it. Mono face, the Arch art in the accent, keys in
// the accent, values in the ink, the two rows of colour blocks recoloured to accent steps and greys.
// info: { user, host, os, model, kernel, uptime, pkgs, shell, wm, cpu, gpus: [..], mem } (strings), read by PsSystem.
Item {
    id: h
    property var sys
    readonly property var pk: sys.pk
    property var info: ({})
    Layout.fillWidth: true
    implicitHeight: Math.round(width * 540 / 1080)
    readonly property real sc: width / 1080
    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    readonly property int fs: 16
    readonly property int lh: 20
    readonly property real cw: ruler.implicitWidth
    readonly property real pad: 16
    readonly property real termAlpha: (sys.cfg && sys.cfg.termAlpha !== undefined) ? sys.cfg.termAlpha : 0.9
    readonly property color acc: pk.accentSubtle
    readonly property color accRaw: pk.sysAccent
    Text { id: ruler; visible: false; text: "M"; font { family: h.mono; pixelSize: h.fs } }
    component M: Text { color: h.pk.fg; font { family: h.mono; pixelSize: h.fs } }

    // the standard Arch art that fastfetch / neofetch print (fastfetch -l arch)
    readonly property var art: [
        "                     -`                 ",
        "                    .o+`                ",
        "                   `ooo/                ",
        "                  `+oooo:               ",
        "                 `+oooooo:              ",
        "                 -+oooooo+:             ",
        "               `/:-:++oooo+:            ",
        "              `/++++/+++++++:           ",
        "             `/++++++++++++++:          ",
        "            `/+++ooooooooooooo/`        ",
        "           ./ooosssso++osssssso+`       ",
        "          .oossssso-````/ossssss+`      ",
        "         -osssssso.      :ssssssso.     ",
        "        :osssssss/        osssso+++.    ",
        "       /ossssssss/        +ssssooo/-    ",
        "     `/ossssso+/:-        -:/+osssso+-  ",
        "    `+sso+:-`                 `.-/+oso: ",
        "   `++:.                           `-/+/",
        "   .`                                 `/"
    ]
    readonly property string user: info.user || ""
    readonly property string host: info.host || ""
    readonly property var rows: [
        ["OS", info.os || ""], ["Host", info.model || ""], ["Kernel", info.kernel || ""], ["Uptime", info.uptime || ""],
        ["Packages", info.pkgs ? info.pkgs + " (pacman)" : ""], ["Shell", info.shell || ""], ["WM", info.wm ? info.wm + " (Wayland)" : ""],
        ["Terminal", "foot"], ["CPU", info.cpu || ""]
    ].concat((info.gpus || []).map(g => ["GPU", g])).concat([["Memory", info.mem || ""]])
    readonly property var steps: [1, 0.82, 0.66, 0.52, 0.4, 0.29, 0.2, 0.12]

    PsScreen { sys: h.sys; anchors.fill: parent; implicitHeight: h.implicitHeight; round: h.pk.rSurface
      Item { id: vs; width: 1080; height: h.height / h.sc; scale: h.sc; transformOrigin: Item.TopLeft
        // the terminal window, starting under the island (38 + 12 gap)
        PkSquircle { id: win; x: 60; y: 50; width: 960; height: 2 * h.pad + 22 * h.lh; radius: 12
                     color: Qt.rgba(0, 0, 0, h.termAlpha); outlined: true; strokeColor: h.pk.veil(0.10)
            // prompt
            Row { x: h.pad; y: h.pad
                M { text: h.user; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                M { text: "@"; color: h.pk.muted }
                M { text: h.host; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                M { text: " ~ "; color: h.pk.soft }
                M { text: "\u276f "; color: h.acc }
                M { text: "fastfetch" } }
            // the logo
            M { x: h.pad; y: h.pad + 2 * h.lh; color: h.acc; text: h.art.join("\n"); lineHeight: h.lh; lineHeightMode: Text.FixedHeight }
            // the facts, one terminal row each, starting on the logo's second row
            Item { x: h.pad + 43 * h.cw; y: h.pad + 3 * h.lh
                Row { y: 0
                    M { text: h.user; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                    M { text: "@" }
                    M { text: h.host; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } } }
                M { y: h.lh; text: new Array((h.user + "@" + h.host).length + 1).join("-"); color: h.pk.muted }
                Repeater {
                    model: h.rows
                    delegate: Row {
                        id: ln
                        required property var modelData
                        required property int index
                        y: (2 + index) * h.lh
                        M { text: ln.modelData[0]; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                        M { text: ": " }
                        M { text: ln.modelData[1] }
                    }
                }
                Repeater {   // the two rows of colour blocks fastfetch ends with: accent steps, then greys
                    model: 2
                    delegate: Row {
                        id: br
                        required property int index
                        y: (2 + h.rows.length + 1 + index) * h.lh
                        Repeater {
                            model: h.steps
                            Rectangle { required property real modelData; width: 3 * h.cw; height: h.lh
                                        color: br.index === 0 ? Qt.rgba(h.accRaw.r, h.accRaw.g, h.accRaw.b, modelData)
                                                              : Qt.rgba(h.pk.fg.r, h.pk.fg.g, h.pk.fg.b, modelData * 0.85) }
                        }
                    }
                }
            }
            // the next prompt, waiting
            Row { x: h.pad; y: h.pad + 21 * h.lh
                M { text: h.user; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                M { text: "@"; color: h.pk.muted }
                M { text: h.host; color: h.acc; font { family: h.mono; pixelSize: h.fs; weight: Font.Bold } }
                M { text: " ~ "; color: h.pk.soft }
                M { text: "\u276f "; color: h.acc }
                Rectangle { y: 2; width: h.cw; height: h.lh - 4; color: h.pk.soft } }
        }
        // the real island at real size, idle: the clock
        PsIsle { sys: h.sys; floating: false; animate: false; w: 300; h: 38; round: 19; flare: 12
            Text { anchors.centerIn: parent; text: Qt.formatTime(new Date(), "HH:mm"); color: h.pk.fg
                   font { family: h.pk.font; pixelSize: 13; weight: Font.Bold } } }
      }
    }
}
