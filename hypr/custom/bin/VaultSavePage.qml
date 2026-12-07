import QtQuick

// panacea-local (panacea-island): "Save password?", drawn with the kit. Replaces Panacea's
// VaultSaveView (same `sys` API: vaultPrompt {pw, label}, vaultUnlocked, vaultBusy, vaultError,
// unlockVault, vaultHas, dismissVaultPrompt) plus portal-patch v111's save flow: vaultSaveState
// ("" | saving | saved | local | error | exists), vaultSaveMsg, vaultSavePrompt(label, login),
// vaultSaveRetry(). The island offers it when something that looks like a password lands on the
// clipboard; saved logins go to Proton Pass. The card stays until the save has finished and shows
// how it went (a notification does that instead if the card was closed meanwhile).
FocusScope {
    id: view
    property var sys
    readonly property var t: sys.pk
    readonly property var prompt: sys.vaultPrompt
    readonly property string st: view.sys.vaultSaveState || ""
    // unlocked on this card and it turns out Proton already has it: nothing to offer
    readonly property bool known: view.st === "" && view.sys.vaultUnlocked && !!view.prompt
                                  && view.sys.vaultHas(String(view.prompt.pw))
    readonly property string phase: view.known ? "exists" : view.st
    readonly property bool asking: view.phase === ""
    readonly property bool good: view.phase === "saved" || view.phase === "exists"

    implicitHeight: col.implicitHeight

    Component.onCompleted: view.forceActiveFocus()
    // restarts when its target changes: unlocking takes seconds, longer than one grab's tries
    FocusGrabber {
        id: grab
        target: !view.asking ? view : view.sys.vaultUnlocked ? name.input : pw.input
        onTargetChanged: { grab.tries = 0; grab.restart(); }
    }

    Keys.onEscapePressed: view.sys.dismissVaultPrompt()
    Keys.onReturnPressed: if (!view.asking && view.phase !== "saving") view.sys.dismissVaultPrompt()
    Keys.onEnterPressed: if (!view.asking && view.phase !== "saving") view.sys.dismissVaultPrompt()

    // done: the card closes by itself a moment later
    Timer {
        interval: 1800
        running: view.good && view.sys.expanded
        onTriggered: view.sys.dismissVaultPrompt()
    }

    function save() {
        if (!view.prompt || !view.sys.vaultUnlocked) return;
        view.sys.vaultSavePrompt(name.text.length ? name.text : "Untitled", login.text);
    }

    Column {
        id: col
        width: parent.width
        spacing: view.t.s4

        // side rule: the mark in the icon column (24), title and line on the text column (56)
        Row {
            x: view.t.side; width: parent.width - 2 * view.t.side; spacing: view.t.rowText - view.t.iMd
            PkIcon { sys: view.sys; size: view.t.iMd
                     name: view.good ? "check" : view.phase === "error" || view.phase === "local" ? "warning-circle" : "key"
                     filled: !view.good; active: view.good   // the thick check
                     color: view.phase === "error" ? view.t.accentText : view.t.fg
                     y: 1 }
            Column {
                width: parent.width - view.t.iMd - parent.spacing; spacing: 2
                PkText { sys: view.sys; role: "emph"; width: parent.width; elide: Text.ElideRight
                         text: view.phase === "saving" ? "Saving…"
                             : view.phase === "saved" ? "Saved to Proton Pass"
                             : view.phase === "exists" ? "Already in Proton Pass"
                             : view.phase === "local" ? "Saved on this computer only"
                             : view.phase === "error" ? "Couldn't save to Proton Pass"
                             : "Save password?" }
                PkText { sys: view.sys; role: "sub"; width: parent.width
                         wrapMode: view.phase === "error" || view.phase === "local" ? Text.WordWrap : Text.NoWrap
                         elide: Text.ElideRight; maximumLineCount: 4
                         text: view.phase === "saving" || view.phase === "saved" ? String(view.sys.vaultSaveLabel || "")
                             : view.phase === "exists" ? "Nothing to save"
                             : view.phase === "local" || view.phase === "error" ? String(view.sys.vaultSaveMsg || "")
                             : view.sys.vaultBusy ? "Unlocking…"
                             : view.sys.vaultUnlocked ? "It will be saved to Proton Pass"
                             : "Unlock with your user password first" }
            }
        }

        // the vault is locked: ask for the user password first
        PkField {
            id: pw
            visible: view.asking && !view.sys.vaultUnlocked
            sys: view.sys; width: parent.width
            password: true; placeholder: "User password"
            enabled: !view.sys.vaultBusy
            onAccepted: { view.sys.unlockVault(text); text = ""; }
        }
        Row {
            visible: view.asking && !view.sys.vaultUnlocked && view.sys.vaultError.length > 0
            x: view.t.side; width: parent.width - 2 * view.t.side; spacing: view.t.rowText - view.t.iMd
            PkIcon { sys: view.sys; name: "warning-circle"; size: view.t.iMd; color: view.t.accentText }
            PkText { sys: view.sys; role: "label"; width: parent.width - view.t.rowText; wrapMode: Text.WordWrap
                     color: view.t.accentText; text: view.sys.vaultError }
        }

        // open: where it's from, the login, and the password (dots only)
        PkSquircle {   // G2 (ui/DESIGN.md)
            visible: view.asking && view.sys.vaultUnlocked
            width: parent.width; height: fields.implicitHeight + 2 * view.t.s2
            radius: view.t.rSurface; color: view.t.surface
            Column {
                id: fields
                y: view.t.s2; width: parent.width; spacing: view.t.s1
                PkField { id: name; sys: view.sys; width: parent.width; color: "transparent"; border.width: 0
                          placeholder: "Where it's from"
                          text: view.prompt ? String(view.prompt.label || "") : ""
                          onAccepted: view.save() }
                PkField { id: login; sys: view.sys; width: parent.width; color: "transparent"; border.width: 0
                          placeholder: "Login (optional)"; onAccepted: view.save() }
                PkRow { sys: view.sys; icon: "password"; title: "Password"
                        value: view.prompt ? "•".repeat(Math.min(16, String(view.prompt.pw).length)) : "" }
            }
        }

        Row {
            anchors.right: parent.right; spacing: view.t.s2
            PkTextButton { sys: view.sys; visible: view.asking; text: "Not now"; anchors.verticalCenter: parent.verticalCenter
                           onClicked: view.sys.dismissVaultPrompt() }
            PkButton { sys: view.sys; kind: "primary"; visible: view.asking; text: "Save"
                       enabled: view.sys.vaultUnlocked && !view.sys.vaultBusy; onClicked: view.save() }
            // saving: the card can go; the result then comes as a notification
            PkTextButton { sys: view.sys; visible: view.phase === "saving"; text: "Hide"; anchors.verticalCenter: parent.verticalCenter
                           onClicked: view.sys.dismissVaultPrompt() }
            PkTextButton { sys: view.sys; visible: view.phase === "error" && view.sys.vaultUnlocked
                           text: "Try again"; anchors.verticalCenter: parent.verticalCenter; onClicked: view.sys.vaultSaveRetry() }
            PkButton { sys: view.sys; kind: view.phase === "error" && view.sys.vaultUnlocked ? "primary" : "secondary"
                       visible: !view.asking && view.phase !== "saving"
                       text: view.good ? "Done" : "Close"; onClicked: view.sys.dismissVaultPrompt() }
        }
    }
}
