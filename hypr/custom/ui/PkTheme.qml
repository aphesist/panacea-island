import QtQuick
import QtCore
import "PkOklab.js" as Ok

// Panacea kit (panacea-config: hypr/custom/ui) - the design tokens. The shell holds one
// instance as `sys.pk`; every Pk component and every page reads from it. See DESIGN.md.
QtObject {
    id: t
    property var sys

    // ---- corners and insets: one inset everywhere, concentric radii, G2 corners (DESIGN.md)
    readonly property real rIsland: sys && sys.cfg.islandRadius > 0 ? sys.cfg.islandRadius : 32
    readonly property int inset: 10                                 // island edge -> any surface in it (sides, bottom)
    readonly property real rSurface: Math.max(6, rIsland - inset)   // cards, tiles, groups, boxes in the island (22)
    function rNested(r) { return Math.max(6, r - 10); }              // a control one inset inside a surface of radius r
    readonly property real rControl: rNested(rSurface)              // rows, keys, art inside a card (12)
    readonly property real rSmall: rControl                         // old name for rControl (art, code boxes)
    function concentric(outer, inset) { return Math.max(6, outer - inset); }   // anything else: r = outer - inset
    readonly property real smooth: 0.6                              // PkSquircle corner smoothing (clothoid G2)

    // ---- the side rule (SYSTEM.md 1.3): nothing hugs the island side. Content (titles, section labels,
    // subtitles, toggles, trailing text) sits on island side + inset + 10 = 20, mirrored on the right;
    // surfaces (tiles, fields, hover wash, menus) reach out to the 10 inset and pad 10 inside, so their
    // own content lands back on 20. Rows: icon on the lead axis (centre x 28), text column at 56.
    readonly property int contentInset: 2 * inset                   // island side -> content edge (20)
    readonly property int side: contentInset - inset                // the same edge inside a page / surface (pages sit at the inset): 10
    readonly property int textCol: 56                               // island side -> a row's text column
    readonly property int rowText: textCol - contentInset           // lead axis edge -> text column (36)
    // compact pill (SYSTEM.md 2.1): an icon of size `icon` is centred on the end cap's centre (x = h / 2):
    // its box starts at h / 2 - icon / 2 (20 -> 9, the 22 slot -> 8, a 26 ring or art -> 6; floating h 40: 10 / 9 / 7).
    function pillPad(h, icon) { return Math.round(h / 2 - icon / 2); }
    // the older inset (cap centre + 3) that BotsPill, the split halves and MpvBar still lay out on (not the compact-pill grammar)
    function sidePad(h, icon) { return Math.round(h / 2 - icon / 2 + 3); }

    // ---- colour: black, white, greys, one red
    readonly property color fg: "#ffffff"
    readonly property color bg: "#000000"
    readonly property color on: "#f4f4f4"                  // a tile that's on, the main action, a switch that's on
    readonly property color onInk: "#0a0a0a"               // what sits on `on`
    readonly property color onSub: Qt.rgba(0, 0, 0, 0.5)
    readonly property color muted: Qt.rgba(1, 1, 1, 0.45)  // subtitles, captions, quiet icons
    readonly property color soft: Qt.rgba(1, 1, 1, 0.7)    // secondary text that still reads
    readonly property color faint: Qt.rgba(1, 1, 1, 0.28)  // placeholders, disabled
    readonly property color track: Qt.rgba(1, 1, 1, 0.12) // empty part of sliders, switches, bars
    readonly property color dotOff: Qt.rgba(1, 1, 1, 0.12)
    readonly property color accent: "#d71921"              // the one red: dots, recording, errors, destructive
    readonly property color accentText: "#ff7a7f"          // red that reads as text on black
    function veil(a) { return Qt.rgba(1, 1, 1, a); }
    // surfaces: a mostly black island (OLED); every screen uses these, never its own greys (DESIGN.md)
    readonly property color surface: veil(0.04) // a card, tile, field, composer box
    readonly property color surfaceLow: veil(0.025) // a large work area (editor, a detail pane)
    readonly property color surfaceHover: veil(0.12) // a card / tile / chip / field under the pointer or with focus
    readonly property color surfaceSolid: "#0a0a0a" // `surface` over black, opaque (fades over a card, solid backings)
    readonly property color hover: veil(0.12) // a row or bare control under the pointer
    readonly property color hoverPill: veil(0.12) // the island's tab strip (tabs, gear, power, bell) under the pointer: .04 doesn't read on pure black (owner, build 6)
    readonly property color selected: veil(0.08) // the selected tab / nav item / segment / row
    readonly property color pressed: veil(0.11)
    readonly property color control: veil(0.065) // a filled secondary button, key or icon backing at rest
    readonly property color controlHover: veil(0.12) // ... under the pointer (pressed: `pressed`)
    readonly property color bubble: veil(0.07) // your own message in a chat
    readonly property color raised: "#121212" // something floating over content (menu, popover, picker, find bar)
    readonly property color divider: veil(0.06) // the rare hairline: menu separators, chart grid
    readonly property color stroke: veil(0.14) // a surface's hairline outline (PkSquircle outlined: black fill + stroke, Grok-like; on trial)
    readonly property color selection: veil(0.25)          // selected text
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.55)  // code and log text sunk into a card

    // ---- the system accent (SYSTEM.md section 10): user-chosen colour (default Iris), three levels. Persisted in
    // island-prefs.json (PkPrefs). Components bind to the DERIVED tokens, which already include the level and
    // fade in OKLab (~280 ms); at Monochrome each one equals its old white / grey exactly. The red `accent`
    // above stays the semantic colour (recording, errors) and is never replaced.
    //   accentOn / accentKnob   a switch that is on, a badge: fill + the ink on it (subtle and full)
    //   accentSubtle            focus ring, link, tab indicator, caret (subtle and full)
    //   accentFull / accentFullOn   sliders, progress, selected glyph, checkmark fill, active workspace pill (full only)
    //   selectionAccent         selected text (the highlight colour, translucent)
    //   chargeDeep / chargeBright   the charging liquid (PkCharge deepC / brightC)
    readonly property PkPrefs prefs: PkPrefs {}
    readonly property string colourLevel: prefs.adapter.colourLevel
    readonly property int levelIndex: colourLevel === "full" ? 2 : colourLevel === "monochrome" ? 0 : 1
    property real blendSub: levelIndex >= 1 ? 1 : 0
    property real blendFull: levelIndex >= 2 ? 1 : 0
    Behavior on blendSub { NumberAnimation { duration: t.still ? 0 : 280; easing.type: Easing.OutCubic } }
    Behavior on blendFull { NumberAnimation { duration: t.still ? 0 : 280; easing.type: Easing.OutCubic } }
    readonly property PkColorTween accTween: PkColorTween { to: t.prefs.adapter.accentColor; live: t.prefs.ready; duration: t.still ? 0 : 280 }
    readonly property PkColorTween hlTween: PkColorTween { to: t.prefs.adapter.highlightColor; live: t.prefs.ready; duration: t.still ? 0 : 280 }
    readonly property color sysAccent: accTween.shown          // the chosen colour itself (swatches, previews)
    readonly property color sysHighlight: hlTween.shown
    function mixc(a, b, k) { var r = Ok.blend(Qt.color(a), Qt.color(b), k); return Qt.rgba(r[0], r[1], r[2], 1); }
    function setPref(k, v) { prefs.set(k, v); }
    readonly property color accentOn: mixc(on, sysAccent, blendSub)
    readonly property color accentKnob: mixc(onInk, "#ffffff", blendSub)
    readonly property color accentSubtle: mixc(fg, sysAccent, blendSub)
    readonly property color link: accentSubtle
    readonly property color accentFull: mixc(fg, sysAccent, blendFull)
    readonly property color accentFullOn: mixc(on, sysAccent, blendFull)
    readonly property color selectionAccent: { var c = mixc("#ffffff", sysHighlight, blendSub); return Qt.rgba(c.r, c.g, c.b, 0.25 + 0.10 * blendSub); }
    readonly property color codeAccent: mixc(fg, Qt.lighter(sysAccent, 1.24), blendSub)   // inline code & code blocks on black (white in Monochrome)
    readonly property color accentFullInk: mixc(onInk, "#ffffff", blendFull)               // legible ink inside Full-accent filled controls (PkVSlider)
    readonly property color chargeDeep: mixc("#4a4a4a", Qt.darker(sysAccent, 2.0), blendSub)
    readonly property color chargeBright: mixc("#f4f4f4", Qt.lighter(sysAccent, 1.2), blendSub)
    // the plug-in glow round the island: a premium three-hue sweep around the accent (like the old green / teal / lime),
    // vivid and light; white greys in Monochrome
    function glowTone(c, d, l) { var q = Qt.color(c); var h = q.hslHue < 0 ? 0 : q.hslHue; return Qt.hsla((h + d + 1) % 1, Math.max(0.85, q.hslSaturation), l, 1); }
    // the AI orb's edge glow: the accent itself, lighter and deeper in OKLab (hue stays put), so it reads as the orb's colour
    readonly property var aiGlowColors: [String(mixc("#ffffff", mixc(sysAccent, "#ffffff", 0.38), blendSub)), String(mixc("#e8e8e8", sysAccent, blendSub)), String(mixc("#bdbdbd", mixc(sysAccent, "#000000", 0.22), blendSub))]
    readonly property var chargeGlowColors: [String(mixc("#ffffff", glowTone(sysAccent, 0, 0.68), blendSub)), String(mixc("#e8e8e8", glowTone(sysAccent, -0.12, 0.58), blendSub)), String(mixc("#bdbdbd", glowTone(sysAccent, 0.10, 0.74), blendSub))]

    // ---- spacing and layout
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s5: 20
    readonly property int pad: inset           // the island's inset for pages (= inset, 10)
    readonly property int gap: Math.round(0.75 * inset)   // between cards in a grid (8)
    readonly property int groupGap: 16         // between groups
    readonly property int rowInset: 6          // a row's inset inside a PkSection / menu panel (row wash r = concentric(rSurface, rowInset) = 16)
    readonly property int rowH: 44
    readonly property int rowH2: 52            // a row with a subtitle

    // ---- type: the theme's font; weight carries hierarchy, not size jumps
    readonly property string font: sys ? sys.fontFam : "JetBrainsMono Nerd Font"
    readonly property int tCaption: 11
    readonly property int tLabel: 12
    readonly property int tBody: 13
    readonly property int tEmph: 14
    readonly property int tTitle: 20
    readonly property int tDisplay: 42

    // ---- icons: Fluent UI System Icons (Regular when off, Filled / thickened when active; PkIcon,
    // PkIcons.js); Phosphor stays for the brand marks. Loaded from the files, not looked up by
    // name: a shell started before the fonts were installed never sees them in its font list
    // (Qt reads it once, at start)
    readonly property string fontDir: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/fonts/phosphor/"
    readonly property string fluentDir: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/fonts/fluent/"
    readonly property FontLoader boldFont: FontLoader { source: t.fontDir + "Phosphor-Bold.ttf" }
    readonly property FontLoader fillFont: FontLoader { source: t.fontDir + "Phosphor-Fill.ttf" }
    readonly property FontLoader fluentRegFont: FontLoader { source: t.fluentDir + "FluentSystemIcons-Regular.ttf" }
    readonly property FontLoader fluentFillFont: FontLoader { source: t.fluentDir + "FluentSystemIcons-Filled.ttf" }
    readonly property string iconBold: boldFont.status === FontLoader.Ready ? boldFont.name : "Phosphor-Bold"
    readonly property string iconFill: fillFont.status === FontLoader.Ready ? fillFont.name : "Phosphor-Fill"
    readonly property string iconReg: fluentRegFont.status === FontLoader.Ready ? fluentRegFont.name : "FluentSystemIcons-Regular"
    readonly property string iconFilled: fluentFillFont.status === FontLoader.Ready ? fluentFillFont.name : "FluentSystemIcons-Filled"
    // PkCritter cells: 2 px in a pill, 3 px in a card
    readonly property int critterPill: 2
    readonly property int critterCard: 3
    readonly property int iXs: 14
    readonly property int iSm: 16
    readonly property int iMd: 20
    readonly property int iLg: 24
    readonly property int iXl: 28

    // ---- motion (follows Reduce motion)
    readonly property bool still: sys ? !!sys.noMotion : false
    readonly property int dFast: still ? 0 : 120
    readonly property int dBase: still ? 0 : 200
    readonly property int dSlow: still ? 0 : 320
}
