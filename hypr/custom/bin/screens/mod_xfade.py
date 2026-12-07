"""The kit's scroll fade (build 10): Files' list, grid and Open with list fade out at an edge where
there is more to scroll to (PkScrollFade as the Flickable's layer effect, only while it can scroll).
Applied after the other FilesView modules (module order)."""

NEEDS = {"FilesView.qml": "panacea-local portal patch"}

_FADE = "layer.enabled: {i}.contentHeight > {i}.height + 1   // build 10: the kit's scroll fade\n{p}layer.effect: PkScrollFade {{ flick: {i} }}\n"

PATCHES = {"FilesView.qml": [
    ('                ListView {\n                    id: list\n                    visible: view.mode === "list"\n',
     '                ListView {\n                    id: list\n                    ' + _FADE.format(i="list", p="                    ")
     + '                    visible: view.mode === "list"\n'),
    ('                GridView {\n                    id: grid\n                    visible: view.mode === "grid"\n',
     '                GridView {\n                    id: grid\n                    ' + _FADE.format(i="grid", p="                    ")
     + '                    visible: view.mode === "grid"\n'),
    ('            ListView {\n                Layout.fillWidth: true\n                Layout.preferredHeight: Math.min(apps.count * 44, 520)\n',
     '            ListView {\n                id: appsList\n                ' + _FADE.format(i="appsList", p="                ")
     + '                Layout.fillWidth: true\n                Layout.preferredHeight: Math.min(apps.count * 44, 520)\n'),
]}
