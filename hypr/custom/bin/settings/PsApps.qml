import QtQuick
import QtQuick.Layouts

// panacea-island settings: which built-in tools are on, search, and the terminal.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }

    PsGroup {
        sys: page.sys
        title: "Built in"
        PsTiles {
            sys: page.sys
            Layout.fillWidth: true
            tileW: 92
            items: [
                { key: "featLauncher", text: "Search", icon: "magnifying-glass", on: page.cfg.featLauncher },
                { key: "featLaunchpad", text: "Launchpad", icon: "squares-four", on: page.cfg.featLaunchpad },
                { key: "featFiles", text: "Files", icon: "folder", on: page.cfg.featFiles },
                { key: "featClipboard", text: "Clipboard", icon: "clipboard", on: page.cfg.featClipboard },
                { key: "featVault", text: "Passwords", icon: "key", on: page.cfg.featVault },
                { key: "featCalendar", text: "Calendar", icon: "calendar", on: page.cfg.featCalendar },
                { key: "featThemes", text: "Wallpapers", icon: "image", on: page.cfg.featThemes },
                { key: "featMedia", text: "Media", icon: "music-note", on: page.cfg.featMedia },
                { key: "featLock", text: "Lock", icon: "lock", on: page.cfg.featLock }
            ]
            onFlipped: (k, v) => page.set(k, v)
        }
        PsSwitch { sys: page.sys; label: "Files opens as a window"; on: page.cfg.filesWindow; onToggled: v => page.set("filesWindow", v) }
        PsSwitch { sys: page.sys; label: "Offer to save copied passwords"; on: page.cfg.vaultCapture; onToggled: v => page.set("vaultCapture", v) }
        SetPick { sys: page.sys; label: "Web search"; value: page.cfg.searchEngine
                  options: [{ id: "duckduckgo", text: "DuckDuckGo" }, { id: "google", text: "Google" }, { id: "bing", text: "Bing" }, { id: "brave", text: "Brave" }, { id: "yandex", text: "Yandex" }]
                  onPicked: id => page.set("searchEngine", id) }
    }

    PsGroup {
        sys: page.sys
        title: "Terminal"
        Item {
            id: term
            Layout.fillWidth: true
            implicitHeight: 84
            PsScreen {
                sys: page.sys; anchors.fill: parent; dim: 0; round: page.t.rControl
                Rectangle { anchors.fill: parent; color: "black"; opacity: page.cfg.termAlpha }
                Row {
                    x: 16; y: 18
                    Text { text: "~ ❯ " + (page.sys.terminalShell || "fish"); color: "white"; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
                    Rectangle { width: 8; height: 16; color: "white"
                                SequentialAnimation on opacity { loops: Animation.Infinite; running: page.visible && !page.sys.noMotion
                                    PauseAnimation { duration: 500 } NumberAnimation { to: 0; duration: 60 }
                                    PauseAnimation { duration: 500 } NumberAnimation { to: 1; duration: 60 } } }
                }
            }
        }
        SetSlider { sys: page.sys; label: "Background"; from: 0.5; to: 1.0; step: 0.01; value: page.cfg.termAlpha
                    valueText: Math.round(page.cfg.termAlpha * 100) + "%"
                    onMoved: v => { page.set("termAlpha", v); page.sys.applyTermAlpha(); } }
        SetSelect { sys: page.sys; label: "Shell"; options: [{ id: "fish", text: "Fish" }, { id: "zsh", text: "Zsh" }]
                    value: page.sys.terminalShell; enabled: !page.sys.terminalShellPending; onPicked: id => page.sys.setTerminalShell(id) }
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; color: page.sys.terminalShellError ? page.t.accentText : page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
                   text: page.sys.terminalShellPending ? "Setting up…" : page.sys.terminalShellError ? "Couldn't set up the shell" : "Restarting closes open terminals" }
            SetButton { sys: page.sys; text: "Restart terminal"; enabled: !page.sys.terminalShellPending; onClicked: page.sys.restartTerminalServer() }
        }
    }
}
