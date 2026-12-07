import QtQuick
import QtCore

// Panacea kit (panacea-config: hypr/custom/ui) - the design tokens. The shell holds one
// instance as `sys.pk`; every Pk component and every page reads from it. See DESIGN.md.
QtObject {
    id: t
    property var sys

    // ---- corners and insets: one inset everywhere, concentric radii, G2 corners (DESIGN.md)
    readonly property real rIsland: sys && sys.cfg.islandRadius > 0 ? sys.cfg.islandRadius : 26
    readonly property int inset: 12                                 // island edge -> any surface in it (sides, bottom)
    readonly property real rSurface: Math.max(6, rIsland - inset)   // cards, tiles, groups, boxes in the island (14)
    function rNested(r) { return Math.max(6, r - 6); }              // a control 6 px inside a surface of radius r
    readonly property real rControl: rNested(rSurface)              // rows, keys, art inside a card (8)
    readonly property real rSmall: rControl                         // old name for rControl (art, code boxes)
    function concentric(outer, inset) { return Math.max(6, outer - inset); }   // anything else: r = outer - inset
    readonly property real smooth: 0.6                              // PkSquircle corner smoothing (clothoid G2)

    // ---- the side rule (BUILD-SPEC "UNIVERSAL ISLAND SIDE RULE", DESIGN "The side rule"): nothing
    // hugs the island side. Content (icons, titles, section labels, subtitles, toggles, trailing
    // text) sits on island side + inset + 12 = 24, mirrored on the right; surfaces (tiles, fields,
    // hover wash, menus, white main-action pills) reach out to the 12 inset and pad 12 inside, so
    // their own content lands back on 24. Rows: icon column at 24, text column at 56.
    readonly property int contentInset: 2 * inset                   // island side -> content edge (24)
    readonly property int side: contentInset - inset                // the same edge inside a page / surface (pages sit at the inset): 12
    readonly property int textCol: 56                               // island side -> a row's text column
    readonly property int rowText: textCol - contentInset           // icon column -> text column (32: a 20 px icon + 12)
    // compact pill (the collapsed island's toasts and prompts, ~38 high): the lead icon sits under
    // the pill's round end, its centre a touch inside the end cap's centre (h / 2), so it reads
    // centred in the cap and never hugs the side; trailing action text mirrored.
    function pillPad(h, icon) { return Math.round(h / 2 - icon / 2 + 3); }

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

    // ---- spacing and layout
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s5: 20
    readonly property int pad: inset           // the island's inset for pages (= inset, 12)
    readonly property int gap: Math.round(0.75 * inset)   // between cards in a grid (9)
    readonly property int groupGap: 16         // between groups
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
    readonly property int iXs: 14
    readonly property int iSm: 17
    readonly property int iMd: 20
    readonly property int iLg: 24
    readonly property int iXl: 30

    // ---- motion (follows Reduce motion)
    readonly property bool still: sys ? !!sys.noMotion : false
    readonly property int dFast: still ? 0 : 120
    readonly property int dBase: still ? 0 : 200
    readonly property int dSlow: still ? 0 : 320
}
