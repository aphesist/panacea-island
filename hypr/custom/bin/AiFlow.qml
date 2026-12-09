import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// written by portal-patch.py (panacea-island): a sign-in (or install) mid-flow, drawn the same in Settings > AI
// and in the island's "Connect an AI": the lab's logo, where it is, the device code as the hero, the way out.
ColumnLayout {
    id: fl
    property var sys
    property var be
    readonly property var t: sys.pk
    readonly property string lab: be.flowLab
    readonly property var info: be.lab(lab)
    readonly property string name: info ? info.name : lab
    readonly property bool failed: be.flowState === "failed"
    readonly property bool installing: be.flowKind === "install"
    spacing: 12
    Process { id: pCopy }

    RowLayout {
        Layout.fillWidth: true; spacing: 14
        AiLogo { labId: fl.lab; size: 32 }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 3
            Text { text: fl.installing ? "Installing " + fl.name + "'s tool" : "Signing in to " + fl.name; color: fl.t.fg
                   font { family: fl.t.font; pixelSize: 16; weight: Font.DemiBold } }
            RowLayout { spacing: 7
                Rectangle { width: 7; height: 7; radius: 3.5; color: fl.failed ? fl.t.accent : "#FF9F0A" }
                Text { Layout.fillWidth: true; elide: Text.ElideRight; color: fl.t.muted; font { family: fl.t.font; pixelSize: fl.t.tLabel }
                       text: fl.failed ? (fl.installing ? "The install stopped" : "That didn't work") + (fl.be.flowErr ? "  ·  " + fl.be.flowErr : "")
                           : fl.installing ? (fl.be.flowLines.length ? fl.be.flowLines[fl.be.flowLines.length - 1] : "Starting")
                           : fl.be.flowCode ? "Waiting for you"
                           : fl.be.flowNeed === "code" ? (fl.be.flowUrl ? "Finish in the browser, or paste the code below" : "Paste the code the page shows")
                           : fl.be.flowUrl ? "Finish in the browser window that opened" : "Starting" } }
        }
        PkTextButton { sys: fl.sys; text: "Cancel"; onClicked: fl.be.cancel() }
    }
    Text {
        visible: !fl.installing && fl.be.flowCode !== ""
        text: "Type this code on the page"; color: fl.t.soft; font { family: fl.t.font; pixelSize: fl.t.tBody }
    }
    Row {
        visible: !fl.installing && fl.be.flowCode !== ""; spacing: 6
        Repeater {
            model: fl.be.flowCode.split("")
            Item { required property string modelData; width: modelData === "-" ? 16 : 38; height: 50
                PkSquircle { visible: parent.modelData !== "-"; anchors.fill: parent; radius: fl.t.rControl; color: fl.t.control; outlined: true; strokeColor: fl.t.stroke }
                Text { anchors.centerIn: parent; text: parent.modelData === "-" ? "" : parent.modelData; color: fl.t.fg; font { family: fl.t.font; pixelSize: 24; weight: Font.Bold } } }
        }
    }
    Row {
        spacing: 4
        PkButton { sys: fl.sys; visible: !fl.installing && fl.be.flowCode !== ""; text: "Copy code"; icon: "copy"; kind: "primary"
                   onClicked: { pCopy.command = ["wl-copy", fl.be.flowCode]; pCopy.running = true; } }
        PkButton { sys: fl.sys; visible: !fl.installing && fl.be.flowUrl !== ""; text: fl.be.flowCode ? "Open page again" : "Open the window again"; icon: "arrow-square-out"
                   kind: fl.be.flowCode ? "secondary" : "primary"
                   onClicked: Quickshell.execDetached(["xdg-open", fl.be.flowUrl]) }
        PkButton { sys: fl.sys; visible: fl.failed; text: "Try again"; kind: "primary"; onClicked: fl.installing ? fl.be.install(fl.lab) : fl.be.login(fl.lab) }
    }
    PkField {
        visible: !fl.installing && fl.lab === "gemini" && fl.be.flowNeed === "code"
        Layout.fillWidth: true; sys: fl.sys; placeholder: "Paste the code, then Enter"
        onAccepted: { fl.be.submit(text); text = ""; }
    }
}
