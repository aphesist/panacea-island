import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import "PkIcons.js" as Icons
import "PkIconsPh.js" as Ph
import "PkBrands.js" as Brands

// Panacea kit - an icon by name: Fluent UI System Icons (ui/DESIGN.md "Icons"). Keys from PkIcons.js
// ("wifi", "chevron") or the Phosphor names the shell used before ("wifi-high", "caret-right"),
// mapped through PkIcons.byPhosphor. Off = Regular (outline). filled = the Filled glyph: SELECTED / on.
// active = HOVER (BUILD-SPEC "HOVER vs SELECTED"): the outline gets heavier, never filled. Line glyphs
// use their bold drawing (the 14 approved bold SVGs, the Wi-Fi tile's hover); every other glyph is
// the Regular glyph's own outline (PathText) filled and stroked in the same colour, `heavy` px wider
// on each side - the same "outline + same-colour stroke" the bold drawings are made of.
// Brand marks (discord, telegram, spotify, github, youtube, firefox, mullvad, claude, zen; also as
// "discord-logo"...) are the real logos baked by tools/bake-brands.py into PkBrands.js: idle = the
// outside outline, active (hover) = a heavier outline, filled (selected) = the clean solid logo.
// Tint with `color`. Unknown names draw nothing and are logged once.
Text {
    id: ic
    property var sys
    readonly property var t: sys.pk
    property string name: ""
    property bool filled: false
    property bool active: false   // the caller's hover flag; draws nothing (owner 2026-12-07: hover is only the pill behind)
    property int size: t.iMd
    readonly property string brand: Brands.key(name)
    // drawn as thick round strokes (owner 2026-12-07: the composer's icons read thin and straight); 20 box
    readonly property var soft: ({
        "plus": [2, "M10 4.5V15.5M4.5 10H15.5"],
        "arrow-up": [2.1, "M10 15.5V5M5.25 9.5L10 4.75L14.75 9.5"],
        "caret-down": [1.9, "M5.75 8L10 12.25L14.25 8"],
        "note-pencil": [1.7, "M9 3.75H8C5.5 3.75 3.75 5.5 3.75 8V12C3.75 14.5 5.5 16.25 8 16.25H12C14.5 16.25 16.25 14.5 16.25 12V11M13.9 3.9C14.6 3.2 15.7 3.2 16.3 3.8C16.9 4.4 16.9 5.5 16.1 6.2L11.2 11.1L8.7 11.4L9 8.9Z"],
        "images": [1.7, "M7 3.25H12.5C15 3.25 16.75 5 16.75 7.5V13M6.25 6H11C12.8 6 14 7.2 14 9V13.75C14 15.55 12.8 16.75 11 16.75H6.25C4.45 16.75 3.25 15.55 3.25 13.75V9C3.25 7.2 4.45 6 6.25 6ZM4 15.75L7.6 12.5C8.2 12 9 12 9.6 12.5L12.8 15.5"]
    })[name] || null
    // Claude and Zen are drawn here, not baked: the official spark (heavier when selected), and Zen's
    // own mark (its about-logo.svg: three rings, thinner towards the centre; heavier when selected)
    readonly property bool spark: brand === "claude"
    readonly property bool rings: brand === "zen"
    readonly property var brandPath: brand && !spark && !rings ? Brands.path(brand, filled ? "on" : "in", size) : null
    // one weight for the whole set (owner 2026-12-07: Fluent's 1 px outlines read as another icon set):
    // every font glyph, outline or filled, is its own shape widened by `weight`, drawn the same way in
    // both states, so selecting never moves it
    property real weight: size * (key === "gauge" ? 0.005 : 0.017)   // the gauge is dense: more fills it in
    readonly property bool shaped: !!e && !drawn && !soft && !thick && glyph !== ""
    readonly property color ink: Qt.rgba(color.r, color.g, color.b, 1)
    readonly property string key: brand ? "" : Icons.icons[name] ? name : (Icons.byPhosphor[name] || "")
    readonly property var e: key ? Icons.icons[key] : null
    readonly property int master: size <= 20 ? 20 : 24
    readonly property bool on: filled   // the Filled glyph only when selected; hover (active) stays an outline
    // a check mark (Saved, chosen, done) is always the thick one, never the thin outline (BUILD-SPEC)
    readonly property bool thick: key === "check" || (filled && !!e && e.a === "thicken")
    // line glyphs too thin at rest beside the outlined icons (Fluent Regular's 1 px cross): at rest
    // their bold drawing's own fill (1.5 px), on hover / selected the full bold drawing a touch heavier
    readonly property bool restBold: key === "plus"
    // a drawn form (home, the battery's solid pill, a thickened line glyph) or null for the font glyph
    readonly property var drawn: !e ? null
        : ((thick || restBold) && e.a === "thicken" && e.bold) ? e.bold[master]
        : (on && e.svgF) ? e.svgF
        : (!on && e.svg) ? e.svg : null
    readonly property int phCode: !e && name && !brand ? (Ph.map[name] || 0) : 0
    // hover on a font glyph with no bold drawing: the Regular outline, stroked (see the header)
    // never for a plain rest state: the outline must be the same font drawing as the filled one, in the same place
    readonly property bool heavyOutline: thick && !on && !drawn && !!e
    property real heavy: size <= 20 ? 0.6 : 0.7
    readonly property string glyph: drawn ? "" : e ? String.fromCodePoint(on ? e.f[master] : e.r[master])
        : phCode ? String.fromCodePoint(phCode) : ""
    text: heavyOutline || shaped || soft ? "" : glyph
    Loader {
        anchors.fill: parent
        active: ic.soft !== null
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    readonly property real k: ic.size / 20
                    scale: Qt.size(k, k)
                    fillColor: "transparent"; strokeColor: ic.color; strokeWidth: ic.soft[0] * k
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: ic.soft[1] }
                }
                // the pictures button while its shelf is open: the front picture solid, its hills cut out
                ShapePath {
                    readonly property bool on: ic.filled && ic.name === "images"
                    readonly property real k: ic.size / 20
                    scale: Qt.size(k, k)
                    fillColor: on ? ic.color : "transparent"; strokeColor: on ? ic.color : "transparent"; strokeWidth: 1.7 * k
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M6.25 6H11C12.8 6 14 7.2 14 9V13.75C14 15.55 12.8 16.75 11 16.75H6.25C4.45 16.75 3.25 15.55 3.25 13.75V9C3.25 7.2 4.45 6 6.25 6Z" }
                }
                ShapePath {
                    readonly property real k: ic.size / 20
                    scale: Qt.size(k, k)
                    fillColor: "transparent"; strokeColor: ic.filled && ic.name === "images" ? ic.t.bg : "transparent"; strokeWidth: 1.5 * k
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M4 15.4L7.6 12.3C8.2 11.8 9 11.8 9.6 12.3L13 15.4" }
                }
            }
        }
    }
    font.family: e ? (on ? t.iconFilled : t.iconReg) : (filled ? t.iconFill : t.iconBold)
    font.pixelSize: size
    width: size; height: size
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    color: t.fg
    Behavior on color { ColorAnimation { duration: ic.t.dFast } }
    // looked up here, not through `e`: on a name change that binding may not have caught up yet
    onNameChanged: if (name && !Brands.key(name) && !Icons.icons[name] && !Icons.icons[Icons.byPhosphor[name] || ""] && Icons.keep.indexOf(name) < 0) Icons.warnOnce(name, !!Ph.map[name])
    Component.onCompleted: if (name && !e && !brand && Icons.keep.indexOf(name) < 0) Icons.warnOnce(name, !!phCode)
    Loader {
        anchors.fill: parent
        active: ic.drawn !== null && !ic.soft
        opacity: ic.color.a
        layer.enabled: ic.color.a < 1
        layer.smooth: true
        layer.textureSize: Qt.size(width * Screen.devicePixelRatio * 2, height * Screen.devicePixelRatio * 2)
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    readonly property real k: ic.size / ic.drawn.vb
                    scale: Qt.size(k, k)
                    fillRule: ShapePath.WindingFill
                    fillColor: ic.drawn.fill ? ic.ink : "transparent"
                    // a drawn outline glyph (home) on hover: heavier by the same `heavy` as the font glyphs
                    // the check mark: a good deal heavier than the other bold line glyphs (owner, build 8: "thick check")
                    readonly property real extra: ic.key === "check" ? Math.max(0.8, ic.size * 0.065)
                        : ic.restBold ? (ic.thick ? 0.5 : 0)
                        : ic.thick && !ic.on && !(ic.e.a === "thicken" && ic.e.bold) ? ic.heavy
                        : ic.e.a !== "thicken" ? ic.weight : 0
                    readonly property real own: ic.drawn.sw && !(ic.restBold && !ic.thick) ? ic.drawn.sw * k : 0
                    strokeColor: own || extra ? ic.ink : "transparent"
                    strokeWidth: own + extra
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: ic.drawn.d }
                }
            }
        }
    }
    Loader {   // Claude's spark: the official path (24 box) at 17/20 of the icon
        anchors.fill: parent
        active: ic.spark
        opacity: ic.color.a
        layer.enabled: ic.color.a < 1
        layer.smooth: true
        layer.textureSize: Qt.size(width * Screen.devicePixelRatio * 2, height * Screen.devicePixelRatio * 2)
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    readonly property real k: ic.size * 0.94 / 24
                    scale: Qt.size(k, k)
                    startX: 0; startY: 0
                    fillRule: ShapePath.WindingFill
                    fillColor: ic.ink; strokeColor: ic.ink; strokeWidth: ic.size * (ic.filled ? 0.036 : 0.003)
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "m4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255h.1579v-.1457l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429h.2125l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311h1.0321l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364h1.621l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279h-.1822v.1093l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621h-.1275v.17l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246L14.38 17.959l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579h-.0546l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114Z" }
                }
                ShapePath {
                    readonly property real k: ic.size * 0.94 / 24
                    scale: Qt.size(k, k)
                    startX: 0; startY: 0
                    fillRule: ShapePath.WindingFill
                    fillColor: ic.ink; strokeColor: "transparent"; strokeWidth: -1   // the fill again, over the stroke's seams
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "m4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255h.1579v-.1457l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429h.2125l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311h1.0321l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364h1.621l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279h-.1822v.1093l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621h-.1275v.17l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246L14.38 17.959l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579h-.0546l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114Z" }
                }
            }
        }
        transform: Translate { x: ic.size * 0.03; y: ic.size * 0.03 }
    }
    Loader {   // Zen: outer/inner radius of each ring in a 20 box
        anchors.fill: parent
        active: ic.rings
        opacity: ic.color.a
        layer.enabled: ic.color.a < 1
        layer.smooth: true
        layer.textureSize: Qt.size(width * Screen.devicePixelRatio * 2, height * Screen.devicePixelRatio * 2)
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    readonly property real k: ic.size / 20
                    scale: Qt.size(k, k)
                    fillRule: ShapePath.OddEvenFill; fillColor: ic.ink; strokeColor: "transparent"; strokeWidth: -1
                    PathSvg { path: ic.filled ? "M0.7 10a9.3 9.3 0 1 0 18.6 0a9.3 9.3 0 1 0 -18.6 0ZM2.92 10a7.08 7.08 0 1 0 14.16 0a7.08 7.08 0 1 0 -14.16 0ZM4.18 10a5.82 5.82 0 1 0 11.64 0a5.82 5.82 0 1 0 -11.64 0ZM5.73 10a4.27 4.27 0 1 0 8.54 0a4.27 4.27 0 1 0 -8.54 0ZM7 10a3 3 0 1 0 6 0a3 3 0 1 0 -6 0ZM8.18 10a1.82 1.82 0 1 0 3.64 0a1.82 1.82 0 1 0 -3.64 0Z"
                                           : "M1 10a9 9 0 1 0 18 0a9 9 0 1 0 -18 0ZM2.45 10a7.55 7.55 0 1 0 15.1 0a7.55 7.55 0 1 0 -15.1 0ZM4.08 10a5.92 5.92 0 1 0 11.84 0a5.92 5.92 0 1 0 -11.84 0ZM5.08 10a4.92 4.92 0 1 0 9.84 0a4.92 4.92 0 1 0 -9.84 0ZM6.6 10a3.4 3.4 0 1 0 6.8 0a3.4 3.4 0 1 0 -6.8 0ZM7.32 10a2.68 2.68 0 1 0 5.36 0a2.68 2.68 0 1 0 -5.36 0Z" }
                }
            }
        }
    }
    Loader {   // a brand mark: one baked fill per state (PkBrands.js)
        anchors.fill: parent
        active: ic.brandPath !== null
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    readonly property real k: ic.size / ic.brandPath.vb
                    scale: Qt.size(k, k)
                    fillRule: ShapePath.WindingFill
                    fillColor: ic.color; strokeColor: "transparent"; strokeWidth: -1
                    PathSvg { path: ic.brandPath.d }
                }
            }
        }
    }
    TextMetrics { id: tm; font: ic.font; text: ic.heavyOutline || ic.shaped ? ic.glyph : "" }
    FontMetrics { id: fm; font: ic.font }
    Loader {
        anchors.fill: parent
        active: (ic.heavyOutline || ic.shaped) && !ic.soft
        opacity: ic.color.a
        layer.enabled: ic.color.a < 1
        layer.smooth: true
        layer.textureSize: Qt.size(width * Screen.devicePixelRatio * 2, height * Screen.devicePixelRatio * 2)
        sourceComponent: Component {
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: ic.ink
                    strokeColor: ic.ink
                    strokeWidth: ic.shaped ? ic.weight : ic.heavy
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    // placed where the Text draws the same glyph (centred advance, centred line box)
                    PathText { text: ic.glyph; font: ic.font
                               x: (ic.width - tm.advanceWidth) / 2
                               y: (ic.height - fm.height) / 2 + fm.ascent + tm.tightBoundingRect.y }
                }
            }
        }
    }
}
