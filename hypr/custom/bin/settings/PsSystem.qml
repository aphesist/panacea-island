import QtQuick
import QtQuick.Layouts
import Quickshell.Io

// panacea-island settings: the machine (Panacea's System page) with the language on top.
ColumnLayout {
    id: page
    property var sys
    spacing: 22
    property var locales: [{ id: "en", text: "English" }]
    Process {
        command: [page.sys.scriptDir + "/locale.sh", "list"]; running: true
        stdout: StdioCollector { onStreamFinished: {
            var out = String(text).trim().split("\n").map(l => l.split("|")).filter(p => p.length === 2 && p[0].length).map(p => {
                var n = Qt.locale(p[0]).nativeLanguageName; return { id: p[0], text: n ? n + " · " + p[0] : p[1] }; });
            if (out.length) page.locales = out; } }
    }
    PsGroup {
        sys: page.sys
        SetPick { sys: page.sys; label: "Language"; searchable: true; options: page.locales; value: page.sys.cfg.lang; onPicked: id => page.sys.setLang(id) }
    }
    Loader { Layout.fillWidth: true; Component.onCompleted: setSource("SetSystem.qml", { sys: page.sys }) }
}
