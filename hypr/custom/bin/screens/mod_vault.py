# screens-patch module: VaultView's tooltip (build 9, task 2): Qt's default ToolTip (a light outlined box)
# on the "from browsers" button becomes the shell's own tooltip (sys.showTip / hideTip: raised, no outline,
# portal-patch v121). Note: the island draws the vault with VaultPage.qml (portal-patch); VaultView is
# Panacea's original, kept consistent for wherever it is still used.

PATCHES = {"VaultView.qml": [(
    '                ToolTip.visible: scanMa.containsMouse\n'
    '                ToolTip.text: view.sys.tr("Из браузеров")\n',
    '                // panacea-local screens patch: vault tooltip: the shell\'s tooltip (raised, no outline)\n'
    '                Connections {\n'
    '                    target: scanMa\n'
    '                    function onContainsMouseChanged() {\n'
    '                        var tip = view.sys.tr("Из браузеров");\n'
    '                        if (!scanMa.containsMouse) { view.sys.hideTip(tip); return; }\n'
    '                        var p = scanMa.mapToItem(null, 0, scanMa.height / 2);\n'
    '                        view.sys.showTip(tip, p.x, p.y);\n'
    '                    }\n'
    '                }\n'
    '                Component.onDestruction: view.sys.hideTip(view.sys.tr("Из браузеров"))\n'
)]}
