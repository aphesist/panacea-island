pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "PkFeatures.js" as Feat

// written by portal-patch.py (panacea-island) - Settings, the frame, built from the Pk kit. Left: search and
// the sections. Right: the section's title (no paragraph under it), its pages when it has more than one,
// then the page in a centred column. The pages are bin/settings/Ps*.qml (live previews) and, for the
// machine and the services, Panacea's Set*.qml.
Item {
    id: view
    property var sys
    readonly property var t: sys.pk
    property int tab: 0

    implicitWidth: 980
    implicitHeight: 780 + (sys.cardNow ? sys.cardNow.dh : 0)

    readonly property var sections: [
        { id: "island",  title: "Island",           page: "PsIsland.qml", keys: "notch island pill bar height width clock mascot battery volume network weather workspaces corner hide windows split size type key now playing" },
        { id: "look",    title: "Appearance",       page: "PsLook.qml",   keys: "colour color accent highlight level iris motion animation speed bounce spring reduce glow light claude vpn widgets glass font text size theme" },
        { id: "alerts",  title: "Notifications",    page: "PsAlerts.qml", keys: "notifications toast timeout urgent preview sound effects volume osd audio" },
        { id: "time",    title: "Date & Weather",   page: "PsTime.qml",   keys: "clock time date timezone 24 hour seconds weekday weather city key celsius fahrenheit temperature" },
        { id: "display", title: "Displays",         page: "PsDisplay.qml", keys: "display monitor resolution refresh scale arrangement night light brightness rotation" },
        { id: "input",   title: "Mouse & Keyboard", page: "PsInput.qml",  keys: "mouse touchpad pointer cursor speed acceleration keyboard layouts xkb" },
        { id: "keys",    title: "Shortcuts",        page: "PsKeys.qml",   keys: "keyboard shortcuts keybinds hotkeys keys bind super shortcut combo rebind" },
        { id: "apps",    title: "Apps",             page: "PsApps.qml",   keys: "launcher launchpad files clipboard passwords vault calendar wallpapers media lock search engine terminal shell fish zsh" },
        { id: "startup", title: "Open at login",    page: "PsStartup.qml", keys: "startup autostart login boot session services" },
        { id: "ai",      title: "AI",               page: "PsAi.qml",       keys: "ai claude chatgpt openai codex gemini grok copilot openrouter sign in login account api key keys model models default web browser notebook pc actions chat zen approval cards message box command picker shortcuts" },
        { id: "spotify", title: "Spotify",          page: "PsSpotify.qml", keys: "spotify music player library playlists albums liked songs queue search devices mini player" },
        { id: "discord", title: "Discord",          page: "PsDiscord.qml", keys: "discord vesktop voice call mute deafen overlay speaking volume" },
        { id: "bots",    title: "Bots",             page: "PsBots.qml",    keys: "bots boopis agents orb team room approval cards pill" },
        { id: "lock",    title: "Lock Screen",      page: "PsLock.qml",     keys: "lock screen blur password hint" },
        { id: "system",  title: "System",           page: "PsSystem.qml",   keys: "about system cpu ram disk temperature version update language battery charge limit default browser" }
    ]

    readonly property var groups: [
        { id: "island",  title: "Island",           icon: "pill",           pages: ["island"] },
        { id: "look",    title: "Appearance",       icon: "palette",        pages: ["look"] },
        { id: "alerts",  title: "Notifications",    icon: "bell",           pages: ["alerts"] },
        { id: "time",    title: "Date & Weather",   icon: "clock",          pages: ["time"] },
        { id: "display", title: "Displays",         icon: "monitor",        pages: ["display"] },
        { id: "input",   title: "Mouse & Keyboard", icon: "keyboard",       pages: ["input"] },
        { id: "keys",    title: "Shortcuts",        icon: "command",        pages: ["keys"] },
        { id: "apps",    title: "Apps",             icon: "squares-four",   pages: ["apps", "startup"] },
        { id: "ai",      title: "AI",               icon: "sparkle",        pages: ["ai"] },
        { id: "connect", title: "Connections",      icon: "plugs",          pages: ["spotify", "discord", "bots"] },
        { id: "lock",    title: "Lock Screen",      icon: Feat.icon("lock"), pages: ["lock"] },
        { id: "system",  title: "System",           icon: "cpu",            pages: ["system"] }
    ]
    // names other parts of the shell still use for pages that moved
    readonly property var moved: ({ bar: "island", media: "island", cc: "island", clock: "time", weather: "time", motion: "look",
                                    launch: "apps", notif: "alerts", vpn: "system", claude: "ai" })

    function indexOf(id) { for (var i = 0; i < sections.length; i++) if (sections[i].id === id) return i; return -1; }
    function groupForPage(pageId) {
        for (var i = 0; i < groups.length; i++) if (groups[i].pages.indexOf(pageId) >= 0) return groups[i];
        return groups[0];
    }
    function pagesForGroup(group) { return group.pages.map(id => indexOf(id)).filter(i => i >= 0); }
    property string query: ""
    function matches(s) {
        if (!view.query.length) return true;
        var q = view.query.toLowerCase();
        return s.title.toLowerCase().indexOf(q) >= 0 || s.keys.toLowerCase().indexOf(q) >= 0;
    }
    function groupMatches(g) {
        if (!view.query.length || g.title.toLowerCase().indexOf(view.query.toLowerCase()) >= 0) return true;
        return pagesForGroup(g).some(i => view.matches(sections[i]));
    }
    function goGroup(g) {
        var pages = pagesForGroup(g);
        for (var i = 0; i < pages.length; i++) if (view.matches(sections[pages[i]])) { view.tab = pages[i]; return; }
        if (pages.length) view.tab = pages[0];
    }
    function goToSection(id) {
        if (!id) return;
        var i = indexOf(view.moved[id] || id);
        if (i >= 0) view.tab = i;
        view.sys.settingsSection = "";
    }

    readonly property var section: sections[Math.max(0, Math.min(sections.length - 1, tab))]
    readonly property var activeGroup: groupForPage(section.id)
    readonly property var groupPages: pagesForGroup(activeGroup)

    Component.onCompleted: view.goToSection(view.sys.settingsSection)
    Connections {
        target: view.sys
        function onSettingsSectionChanged() { view.goToSection(view.sys.settingsSection); }
        function onSettingsTabChanged() { if (view.tab !== view.sys.settingsTab) view.tab = view.sys.settingsTab; }
    }
    onTabChanged: {
        scroll.contentY = 0; pageLoader.reload();
        if (sys && sys.settingsTab !== tab) sys.settingsTab = tab;   // the shell keeps this page: reopening must not jump home
    }

    RowLayout {
        anchors.fill: parent
        spacing: 24

        // ---- the groups
        ColumnLayout {
            Layout.preferredWidth: 220
            Layout.maximumWidth: 220
            Layout.fillHeight: true
            spacing: 12

            PkSearch {
                id: search
                sys: view.sys; tinted: true
                Layout.fillWidth: true
                placeholder: "Search settings"
                onTextChanged: view.query = text
                onAccepted: { for (var i = 0; i < view.sections.length; i++) if (view.matches(view.sections[i])) { view.tab = i; break; } }
            }

            ListView {
                id: nav
                layer.enabled: nav.contentHeight > nav.height + 1   // the kit's scroll fade (build 10)
                layer.effect: PkScrollFade { flick: nav }
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                model: view.groups
                boundsBehavior: Flickable.DragAndOvershootBounds
                PkRubber {}
                delegate: Rectangle {
                    id: item
                    required property var modelData
                    readonly property bool active: view.activeGroup.id === modelData.id
                    readonly property bool shown: view.groupMatches(modelData)
                    width: nav.width
                    height: shown ? 40 : 0
                    visible: shown
                    radius: height / 2
                    // no pill (BUILD-SPEC): the current group is a filled white icon and a bold white
                    // name; hover fills the icon and whitens the name; icons are never dimmed
                    color: itemMa.containsMouse && !active ? view.t.hover : view.t.veil(0)   // hover wash (BUILD-SPEC "HOVER vs SELECTED"); the current group: filled icon + bold, no pill
                    Behavior on color { ColorAnimation { duration: PkMotion.hover } }
                    PkIcon {
                        sys: view.sys; x: view.t.side; anchors.verticalCenter: parent.verticalCenter   // side rule: 24 from the island side
                        name: item.modelData.icon; size: view.t.iSm; filled: item.active; active: itemMa.containsMouse
                        color: item.active ? view.t.accentFull : view.t.fg   // Full: the selected glyph takes the accent
                    }
                    Text {
                        x: view.t.side + view.t.rowText; width: parent.width - x - 12; anchors.verticalCenter: parent.verticalCenter
                        text: item.modelData.title; elide: Text.ElideRight
                        color: item.active || itemMa.containsMouse ? view.t.fg : view.t.soft
                        font { family: view.t.font; pixelSize: view.t.tBody; weight: item.active ? Font.Bold : Font.Normal }
                    }
                    MouseArea { id: itemMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: view.goGroup(item.modelData) }
                }
            }
        }

        // ---- the page: it runs under its title (frosted there, then gone)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Item {
                id: head
                z: 2
                width: parent.width
                implicitHeight: title.implicitHeight + 8
                Text {
                    id: title
                    x: view.column.x + view.t.side; y: 4; width: view.column.width - 2 * view.t.side
                    text: view.activeGroup.title; color: view.t.fg; elide: Text.ElideRight
                    font { family: view.t.font; pixelSize: view.t.tTitle + 10; weight: Font.Bold }
                }
                PkMenuSelect {
                    sys: view.sys
                    anchors.right: parent.right; anchors.rightMargin: view.column.x + view.t.side - 8
                    anchors.verticalCenter: title.verticalCenter
                    visible: view.groupPages.length > 1
                    options: view.groupPages.map(i => ({ id: String(i), text: view.sections[i].title }))
                    value: String(view.tab)
                    onPicked: id => view.tab = Number(id)
                }
            }

            Flickable {
                id: scroll
                layer.enabled: scroll.contentHeight > scroll.height + 1   // the kit's scroll fade (build 10)
                layer.effect: PkScrollFade { flick: scroll; headLen: head.height + 30 }
                anchors.fill: parent
                anchors.bottomMargin: -view.t.inset
                clip: true
                contentWidth: width
                contentHeight: pageCol.implicitHeight
                boundsBehavior: Flickable.DragAndOvershootBounds
                PkRubber {}
                flickDeceleration: 3000
                ScrollBar.vertical: SetScroll { sys: view.sys }
                ColumnLayout {
                    id: pageCol
                    x: view.column.x
                    width: view.column.width
                    spacing: 12
                    Item { Layout.preferredHeight: head.height - 8 }
                    Loader {
                        id: pageLoader
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        property real rise: 0
                        transform: Translate { y: pageLoader.rise }
                        // read the section from `tab` itself: onTabChanged can run before the
                        // `section` binding updates, which loaded the page you just left
                        function reload() {
                            var sec = view.sections[Math.max(0, Math.min(view.sections.length - 1, view.tab))];
                            if (sec.embed) setSource(sec.page, { sys: view.sys, embedded: true });
                            else setSource(sec.page, { sys: view.sys });
                            if (!view.sys.noMotion) arrive.restart();
                        }
                        Component.onCompleted: reload()
                        ParallelAnimation {
                            id: arrive
                            NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
                            NumberAnimation { target: pageLoader; property: "rise"; from: 14; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                        }
                    }
                    Item { Layout.preferredHeight: 28 }
                }
            }
        }
    }
    // the page's column: centred, never wider than reads well
    readonly property rect column: {
        var w = Math.max(0, view.width - 220 - 24), c = Math.min(w, 640);
        return Qt.rect((w - c) / 2, 0, c, 0);
    }
}
