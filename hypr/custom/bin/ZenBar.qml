import QtQuick
import QtQuick.Layouts
import Quickshell

// written by portal-patch.py (panacea-config) - Zen-only mode: while Zen is alone on the
// screen (floating windows aside), the collapsed island is Zen's address bar and Zen hides
// its own dock. Idle it is small: the site's icon and domain, as wide as they need (like
// the dock). Hovering anywhere on it grows a strip along the top with the island's tabs;
// the address opens the search (ZenSearchView) right there, middle click in a new tab.
// The address and icons come from panacea-dock.uc.js ($XDG_RUNTIME_DIR). Plain code, no AI.
Item {
    id: bar
    property var sys

    readonly property var tab: sys.zenTab || ({})
    readonly property bool web: /^https?:/.test(tab.url || "")
    readonly property string shown: web ? String(tab.host || tab.url).replace(/^www\d*\./, "") : ""   // without www. (as on the dock)
    readonly property bool hovered: hover.hovered

    readonly property int stripH: 34
    // corners and insets (DESIGN.md): while hovered the address field (a 28 px pill, r 14) sits one
    // inset (12) from the island's sides and bottom, and the island's corner is 14 + inset = 24, concentric with the field; the
    // open island's. Idle (field invisible) it stays the pill: 5 px, corner pillH / 2. The inset
    // follows the island's animated height, so the field never meets a corner mid-morph.
    readonly property real fieldH: sys.pillH - 10
    readonly property real extraH: sys.pk.inset - 5
    readonly property real grow: Math.max(0, Math.min(1, (height - sys.pillH) / (stripH + extraH)))
    readonly property real fieldInset: 5 + extraH * grow
    readonly property real islandR: hovered ? fieldH / 2 + sys.pk.inset : sys.pillH / 2
    readonly property real idleW: Math.max(170, Math.min(sys.zenBarW, metrics.advanceWidth + (icon.visible ? 26 : 0) + 64))
    readonly property real hoverW: Math.max(idleW, Math.min(sys.zenBarW, Math.max(320, tabs.implicitWidth + 48)))
    implicitWidth: hovered ? hoverW : idleW
    implicitHeight: hovered ? sys.pillH + stripH + extraH : sys.pillH

    HoverHandler { id: hover }
    // clicks between the tabs and the address stop here: below them, the island's own handler
    // would take them (it opened the media page)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: mouse => mouse.accepted = true
    }

    TextMetrics {
        id: metrics
        font: label.font
        text: label.text
    }

    // ---------------------------------------------------------------- the island's tabs (hover)
    Row {
        id: tabs
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6
        // Shown only where the island already has room for it: the opacity follows the island's
        // animated size (laid out on it, see shell.qml), so no frame shows the strip cut by a corner.
        // `want` only says whether to show it at all; the geometry says how much.
        property real want: bar.hovered ? 1 : 0
        Behavior on want { NumberAnimation { duration: 120 } }
        readonly property real room: Math.max(0, Math.min(1, (bar.height - bar.sys.pillH) / (bar.stripH + bar.extraH)))
                                   * Math.max(0, Math.min(1, (bar.width - tabs.implicitWidth - 12) / 36))
        opacity: want * room * room
        visible: opacity > 0.01

        Repeater {
            // the island's own tab icons: the filled house, Claude's logo, Zen's circles
            model: [{ page: "main", title: "Home", mark: "home" },
                    { page: "chat", title: "AI", mark: "sparkle" },
                    { page: "zentab", title: "Zen", mark: "zen" }]
                   .concat(bar.sys.discordTabShown ? [{ page: "discord", title: "Discord", mark: "discord" }] : [])   // v65: while the Discord tab shows
            delegate: Rectangle {
                id: tabBtn
                required property var modelData
                width: tabRow.implicitWidth + 22
                height: 26
                radius: 13
                color: "transparent"   // a tab strip: the logos always white (BUILD-SPEC); no tab is current here
                PkHoverWash { sys: bar.sys; radius: height / 2; hovered: tabMa.containsMouse }   // the kit's hover pill (G2)
                Row {
                    id: tabRow
                    anchors.centerIn: parent
                    spacing: 7
                    // one icon per tab, the kit's: the house, and the real logos (PkBrands.js) as
                    // outlines, heavier under the pointer; always white (main navigation)
                    PkIcon {
                        sys: bar.sys; anchors.verticalCenter: parent.verticalCenter
                        name: tabBtn.modelData.mark; size: 14; active: tabMa.containsMouse
                        color: bar.sys.colFg
                        Rectangle { visible: tabBtn.modelData.page === "discord" && (bar.sys.discord.mute || bar.sys.discord.deaf)
                                    x: parent.width - 4; y: -2; width: 7; height: 7; radius: 3.5
                                    color: bar.sys.pk.accent; border.width: 1.5; border.color: bar.sys.pk.bg }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tabBtn.modelData.title
                        color: tabMa.containsMouse ? bar.sys.colFg : bar.sys.pk.soft
                        font { family: bar.sys.fontFam; pixelSize: 11; bold: true }
                    }
                }
                MouseArea {
                    id: tabMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.sys.zenOpenIsland(tabBtn.modelData.page)
                }
            }
        }
    }

    // ---------------------------------------------------------------- the address
    Rectangle {
        id: field
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: bar.fieldInset
        anchors.rightMargin: bar.fieldInset
        anchors.bottomMargin: bar.fieldInset
        height: bar.fieldH
        radius: height / 2
        color: fieldMa.containsMouse ? bar.sys.pk.surfaceHover : bar.hovered ? bar.sys.pk.surface : "transparent"
        Behavior on color { ColorAnimation { duration: PkMotion.hover } }

        Row {
            anchors.centerIn: parent
            spacing: 8
            Image {
                id: icon
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                sourceSize: Qt.size(32, 32)
                smooth: true
                source: bar.web && bar.tab.icon ? "file://" + bar.tab.icon : ""
                visible: status === Image.Ready
            }
            Text {
                id: label
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, field.width - 40 - (icon.visible ? 24 : 0))
                text: bar.shown || "Search or address"
                color: bar.shown ? bar.sys.colFg : bar.sys.colMuted
                elide: Text.ElideRight
                textFormat: Text.PlainText
                font { family: bar.sys.fontFam; pixelSize: 13; bold: !!bar.shown }
            }
        }
        MouseArea {
            id: fieldMa
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.IBeamCursor
            onClicked: mouse => bar.sys.zenOpenSearch(mouse.button === Qt.MiddleButton)
        }
    }
}
