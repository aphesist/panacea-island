import QtQuick

// panacea-local: the polkit password card, drawn with the kit (replaces Panacea's AuthView,
// same behaviour as auth-patch.py's version): a bare lock, "Password needed" and one plain
// line (polkit's own wording behind Details), a PkField, the kit's Cancel / Unlock buttons.
// Enter submits, Esc cancels; after a wrong password polkit asks again and the field gets
// its focus back. Fingerprint prompts (fprintd) show as a quiet line, errors in red.
Item {
    id: view
    property var sys
    readonly property var t: sys.pk

    readonly property var flow: sys.authFlow
    property bool showDetails: false
    readonly property string raw: flow ? String(flow.message || "") : ""
    readonly property string action: flow ? String(flow.actionId || "") : ""
    readonly property string supp: flow ? String(flow.supplementaryMessage || "") : ""
    readonly property bool failed: !!(flow && flow.failed)
    readonly property bool fingerMsg: /finger|swipe|touch|dedo/i.test(view.supp)
    readonly property string plain: {
        // pkexec: "Authentication is needed to run `/usr/bin/bash /path/script.sh' as the super user"
        var m = /run [`'"]([^`'"]+)[`'"]/.exec(view.raw);
        if (m || view.action === "org.freedesktop.policykit.exec") {
            var words = m ? m[1].trim().split(/\s+/) : [];
            var name = words.length ? words[0].split("/").pop() : "";
            if (["bash", "sh", "zsh", "fish", "python", "python3", "env", "perl"].indexOf(name) >= 0 && words.length > 1)
                name = words[words[1].charAt(0) === "-" && words.length > 2 ? 2 : 1].split("/").pop();
            return name ? "Enter your password to run " + name + " as administrator."
                        : "Enter your password to run a command as administrator.";
        }
        var a = view.action;
        if (/systemd1/.test(a)) return "Enter your password to manage a system service.";
        if (/NetworkManager|nm-/.test(a)) return "Enter your password to change network settings.";
        if (/packagekit|pacman|pamac|flatpak/i.test(a)) return "Enter your password to install or remove software.";
        if (/login1/.test(a)) return "Enter your password to change power or session settings.";
        if (/udisks/i.test(a)) return "Enter your password to manage a disk.";
        if (/fprint/i.test(a)) return "Enter your password to change fingerprint settings.";
        if (/bluez|bluetooth/i.test(a)) return "Enter your password to change Bluetooth settings.";
        if (/timedate1|hostname1|locale1/.test(a)) return "Enter your password to change system settings.";
        return "Enter your password to allow this change.";
    }

    implicitHeight: col.implicitHeight

    focus: true
    Component.onCompleted: view.forceActiveFocus()
    FocusGrabber { target: pw.input }

    Keys.onEscapePressed: view.cancel()

    // After a wrong password polkit asks again, but the field is disabled while it checks and
    // loses focus: give it back on every request.
    Connections {
        target: view.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged() {
            if (view.flow && view.flow.isResponseRequired) refocus.restart();
        }
    }
    Timer { id: refocus; interval: 30; onTriggered: { pw.input.forceActiveFocus(); pw.input.selectAll(); } }

    function submit() {
        if (!view.flow) return;
        view.flow.submit(pw.text);
        pw.text = "";
    }
    function cancel() {
        if (view.flow) view.flow.cancelAuthenticationRequest();
        view.sys.collapse();
    }

    Column {
        id: col
        width: parent.width
        spacing: view.t.s4

        // a bare lock in the icon column, the title on the text column with Details trailing on its
        // line, one plain line under it; polkit's wording behind Details (side rule, DESIGN)
        Item {
            width: parent.width
            height: headCol.implicitHeight
            PkIcon { id: lockIcon; sys: view.sys; x: view.t.side; y: (titleText.height - height) / 2
                     name: "lock-simple"; filled: true; size: view.t.iMd
                     color: view.failed ? view.t.accentText : view.t.fg }
            Text {
                id: detLink
                visible: view.raw.length > 0
                anchors.right: parent.right; anchors.rightMargin: view.t.side
                y: (titleText.height - height) / 2
                text: view.showDetails ? "Hide" : "Details"
                color: detMa.containsMouse ? view.t.fg : view.t.muted
                font { family: view.t.font; pixelSize: view.t.tCaption; weight: Font.DemiBold }
                Behavior on color { ColorAnimation { duration: view.t.dFast } }
                MouseArea { id: detMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor; onClicked: view.showDetails = !view.showDetails }
            }
            Column {
                id: headCol
                x: view.t.side + view.t.rowText
                width: parent.width - x - view.t.side - (detLink.visible ? detLink.width + view.t.s3 : 0)
                spacing: view.t.s1
                PkText { id: titleText; sys: view.sys; role: "emph"; text: "Password needed"; width: parent.width }
                Text {
                    width: parent.width
                    text: view.plain
                    color: view.t.soft
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    font { family: view.t.font; pixelSize: view.t.tLabel }
                }
            }
        }
        // the details: a well that reaches the inset, its text on the content edge
        PkSquircle {
            visible: view.showDetails
            width: parent.width
            height: detText.implicitHeight + 2 * view.t.s2
            radius: view.t.rSmall
            color: view.t.scrim
            Text {
                id: detText
                x: view.t.side; y: view.t.s2; width: parent.width - 2 * x
                text: view.raw + (view.action ? "\n" + view.action : "")
                color: view.t.muted
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
                font { family: view.t.font; pixelSize: view.t.tCaption }
            }
        }

        // the password
        PkField {
            id: pw
            sys: view.sys
            width: parent.width
            implicitHeight: 42
            // responseVisible: the answer may be shown (not a secret)
            password: !(view.flow && view.flow.responseVisible)
            placeholder: view.flow && view.flow.inputPrompt && !/^password:?\s*$/i.test(String(view.flow.inputPrompt))
                         ? String(view.flow.inputPrompt) : "Password"
            input.enabled: view.flow ? view.flow.isResponseRequired : false
            onAccepted: view.submit()
        }

        // a wrong password (red), or what polkit / fprintd says (quiet, with a fingerprint)
        Row {
            visible: view.failed || view.supp.length > 0
            x: view.t.side; width: parent.width - 2 * view.t.side
            spacing: view.t.rowText - msgIcon.width
            readonly property bool bad: view.failed && !view.fingerMsg
            PkIcon { id: msgIcon; sys: view.sys; size: view.t.iMd; anchors.verticalCenter: parent.verticalCenter
                     name: parent.bad ? "warning" : view.fingerMsg ? "fingerprint" : "info"
                     color: parent.bad ? view.t.accentText : view.t.muted }
            Text {
                width: parent.width - msgIcon.width - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                text: view.supp.length > 0 ? view.supp : "Wrong password, try again"
                color: parent.bad ? view.t.accentText : view.t.soft
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                font { family: view.t.font; pixelSize: view.t.tLabel }
            }
        }

        // footer: Cancel as text, the one white pill out at the inset (its round end concentric
        // with the island's corner: right edge w - 12, bottom 12 from the island's bottom)
        Row {
            anchors.right: parent.right
            spacing: view.t.s2
            PkTextButton { sys: view.sys; text: "Cancel"; anchors.verticalCenter: parent.verticalCenter; onClicked: view.cancel() }
            PkButton { sys: view.sys; kind: "primary"; text: "Unlock"; icon: "lock-simple-open"; implicitWidth: 104
                       enabled: view.flow ? view.flow.isResponseRequired : false
                       onClicked: view.submit() }
        }
    }
}
