import QtQuick
import QtQuick.Layouts

// written by portal-patch.py (panacea-island): the island's "Connect an AI" - what the chat shows whenever no AI is
// signed in (approved onboarding.png). Official STATIC lab logos; each lab's own CLI does the sign-in.
Item {
    id: oc
    property var sys
    property var be
    readonly property var t: sys.pk
    readonly property var rows: [
        { l: "claude", s: "Claude plan" }, { l: "openai", s: "ChatGPT plan, Codex" }, { l: "grok", s: "SuperGrok" },
        { l: "copilot", s: "Copilot plan" }, { l: "gemini", s: "Google account" } ]
    property string confirm: ""      // the lab whose install command is being shown
    readonly property bool flow: be.flowState !== "idle"

    Item {
        anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 20
        // ---- the list
        Item {
            anchors.fill: parent; visible: !oc.flow
            Row { id: marks; anchors.horizontalCenter: parent.horizontalCenter; y: 26; spacing: 20
                Repeater { model: oc.rows; AiLogo { required property var modelData; labId: modelData.l; size: 30 } } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 76; text: "Connect an AI"; color: oc.t.fg; font { family: oc.t.font; pixelSize: 22; weight: Font.Bold } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 108; text: "Sign in with an account you already have."; color: oc.t.muted; font { family: oc.t.font; pixelSize: 13 } }
            Column {
                x: 0; y: 140; width: parent.width
                Repeater {
                    model: oc.rows
                    Item {
                        id: row
                        required property var modelData
                        readonly property var info: oc.be.lab(modelData.l)
                        readonly property bool missing: !!info && !info.cli.installed
                        readonly property bool askInstall: oc.confirm === modelData.l
                        width: parent.width; height: askInstall ? 108 : 54
                        Rectangle { width: parent.width; height: 1; color: oc.t.divider }
                        AiLogo { labId: row.modelData.l; size: 24; x: 4; y: 15 }
                        Text { x: 48; y: 9; text: row.info ? row.info.name : row.modelData.l; color: oc.t.fg; font { family: oc.t.font; pixelSize: 14; weight: Font.DemiBold } }
                        Text { x: 48; y: 29; width: parent.width - 180; elide: Text.ElideRight; color: oc.t.muted; font { family: oc.t.font; pixelSize: 12 }
                               text: row.missing ? "Needs " + row.info.name + "'s command-line tool" : row.modelData.s }
                        PkButton {
                            sys: oc.sys; small: true; anchors.right: parent.right; y: 10
                            text: row.missing ? (row.info.cli.install ? "Install" : "Not available") : "Sign in"
                            enabled: !row.missing || !!row.info.cli.install
                            kind: row.missing ? "secondary" : "primary"
                            onClicked: row.missing ? (oc.confirm = row.askInstall ? "" : row.modelData.l) : oc.be.login(row.modelData.l)
                        }
                        Column {   // the official command, shown; it runs only when you click Run
                            visible: row.askInstall; x: 48; y: 56; spacing: 6
                            Text { text: row.askInstall ? row.info.cli.install : ""; color: oc.t.soft; font { family: "monospace"; pixelSize: 11 } }
                            PkButton { sys: oc.sys; small: true; text: "Run this"; icon: "download"; kind: "primary"
                                       onClicked: { var l = row.modelData.l; oc.confirm = ""; oc.be.install(l); } }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: oc.t.divider }
            }
            PkTextButton { sys: oc.sys; x: -6; y: parent.height - 16 - 30; text: "Use an API key instead"; icon: "key"; onClicked: oc.sys.openSettingsAt("ai") }
            PkTextButton { sys: oc.sys; x: parent.width - width + 6; y: parent.height - 16 - 30; text: "Open AI settings"; icon: "arrow-square-out"; onClicked: oc.sys.openSettingsAt("ai") }
        }
        // ---- mid-flow
        AiFlow { visible: oc.flow; sys: oc.sys; be: oc.be; x: 4; y: 40; width: parent.width - 8 }
    }
}
