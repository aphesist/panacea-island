# screens-patch module: route remaining Panacea-owned view text selection highlights through PkTheme.selectionAccent
NEEDS = {"FilesView.qml": "panacea-local portal patch"}

PATCHES = {
    "WidgetsView.qml": [
        ('selectionColor: Qt.rgba(view.sys.colOn.r, view.sys.colOn.g, view.sys.colOn.b, 0.4)\n                            selectedTextColor: "#ffffff"\n',
         'selectionColor: view.t ? view.t.selectionAccent : Qt.rgba(view.sys.colOn.r, view.sys.colOn.g, view.sys.colOn.b, 0.4)\n                            selectedTextColor: view.t ? view.t.fg : "#ffffff"\n'),
    ],
    "SettingsView.qml": [
        ('selectionColor: Qt.rgba(view.sys.colOn.r, view.sys.colOn.g, view.sys.colOn.b, 0.4)\n',
         'selectionColor: view.sys && view.sys.pk ? view.sys.pk.selectionAccent : Qt.rgba(view.sys.colOn.r, view.sys.colOn.g, view.sys.colOn.b, 0.4)\n'),
    ],
    "ClipboardView.qml": [
        ('                        color: view.sys.colFg\n                        placeholderTextColor: view.sys.colMuted\n',
         '                        color: view.sys.colFg\n                        placeholderTextColor: view.sys.colMuted\n                        selectionColor: view.sys && view.sys.pk ? view.sys.pk.selectionAccent : Qt.rgba(1, 1, 1, 0.25)\n                        selectedTextColor: view.sys.colFg\n'),
    ],
    "FilesView.qml": [
        ('                color: view.sys.colFg\n                placeholderTextColor: view.sys.colMuted\n                placeholderText: "Name"\n',
         '                color: view.sys.colFg\n                placeholderTextColor: view.sys.colMuted\n                placeholderText: "Name"\n                selectionColor: view.sys && view.sys.pk ? view.sys.pk.selectionAccent : Qt.rgba(1, 1, 1, 0.25)\n                selectedTextColor: view.sys.colFg\n'),
    ],
}

REGEX = {
    "LaunchpadView.qml": [
        (r"selectionColor: view\.sys\.colOn", "selectionColor: view.sys && view.sys.pk ? view.sys.pk.selectionAccent : view.sys.colOn", 2),
    ],
}
