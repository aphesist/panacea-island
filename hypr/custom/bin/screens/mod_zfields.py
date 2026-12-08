# screens-patch module (named to run after the Files / Launchpad ones): owner 2026-12-08: the last
# filled text boxes take the composer's look (black, a hairline, lighter with focus) like PkField.

NEEDS = {"FilesView.qml": "panacea-local portal patch"}

PATCHES = {
    "FilesView.qml": [
        ('                color: view.filter.length ? view.sys.pk.surfaceHover : view.sys.pk.surface   // build 7: a field, no stroke\n',
         '                color: view.sys.pk.bg\n'
         '                border.width: 1\n'
         '                border.color: view.filter.length ? view.sys.pk.veil(0.22) : view.sys.pk.stroke\n'),
        ('        color: view.sys.pk.raised   // build 8: raised, no outline\n\n        scale: view.dialogMode.length > 0 ? 1 : 0.97\n',
         '        color: view.sys.pk.bg\n        border.width: 1\n        border.color: dialogField.activeFocus ? view.sys.pk.veil(0.22) : view.sys.pk.stroke\n\n'
         '        scale: view.dialogMode.length > 0 ? 1 : 0.97\n'),
    ],
    "ClipboardView.qml": [
        ('                radius: 12\n                color: Qt.rgba(1, 1, 1, 0.06)\n                border.color: input.activeFocus ? Qt.rgba(1, 1, 1, 0.22) : view.sys.colLine\n',
         '                radius: height / 2\n                color: view.sys.pk.bg\n                border.color: input.activeFocus ? view.sys.pk.veil(0.22) : view.sys.pk.stroke\n'),
    ],
}
