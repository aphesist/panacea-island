# screens-patch module (runs after mod_launchpad): the Launchpad like Apple's (owner 2026-12-08): an even,
# darker frosted desktop, a quiet translucent search bar, bigger tiles (the icons now carry their own shadow
# margin, app-icons.py) that are there at once: ready-made PNGs, loaded at their drawn size, no letters.

PATCHES = {"LaunchpadView.qml": [
    ('    property var iconCache: ({})        // id -> путь, "" — иконки нет\n',
     '    property var iconCache: ({})        // id -> путь, "" — иконки нет\n'
     '    // app-icons.py bumps this file whenever it redraws tiles: the same PNG paths get a new ?rev= and reload\n'
     '    property int iconRev: 0\n'
     '    FileView {\n'
     '        path: Quickshell.env("HOME") + "/.local/share/panacea-island/app-icons/rev"\n'
     '        watchChanges: true; printErrors: false\n'
     '        onFileChanged: reload()\n'
     '        onLoaded: view.iconRev = parseInt(text()) || 0\n'
     '    }\n'),
    ('    readonly property real iconSize: Math.min(96, Math.min(cellW, cellH) * 0.56)\n',
     '    readonly property real iconSize: Math.min(108, Math.min(cellW, cellH) * 0.62)\n'),
    ('''    MultiEffect {
        anchors.fill: parent
        source: shot
        visible: shot.hasContent
        opacity: view.fade
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: 1.0
        blurMultiplier: 1.2
        saturation: 0.15
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: view.fade * (shot.hasContent ? 0.32 : 0.62)
    }
''', '''    PkBackdrop {
        id: frost
        anchors.fill: parent
        source: shot
        dim: 0.52
        visible: shot.hasContent
        opacity: view.fade
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        visible: !shot.hasContent
        opacity: view.fade * 0.75
    }
'''),
    ('            width: 280\n            height: 36\n            radius: 11\n            color: Qt.rgba(1, 1, 1, 0.12)\n            border.color: Qt.rgba(1, 1, 1, search.activeFocus ? 0.26 : 0.14)\n            border.width: 1\n\n            Text {\n                id: lens\n                anchors.left: parent.left\n                anchors.leftMargin: 12\n                anchors.verticalCenter: parent.verticalCenter\n                text: ""\n                color: Qt.rgba(1, 1, 1, 0.6)\n                font { family: view.sys.fontFam; pixelSize: 13 }\n            }\n',
     '            width: 260\n            height: 36\n            color: "transparent"\n            PkGlass {\n                anchors.fill: parent\n                lit: search.text.length > 0\n            }\n            PkIcon {\n                id: lens\n                sys: view.sys\n                anchors.left: parent.left\n                anchors.leftMargin: 14\n                anchors.verticalCenter: parent.verticalCenter\n                name: "magnifying-glass"\n                size: 16\n                color: Qt.rgba(1, 1, 1, 0.7)\n            }\n'),
    ('''            readonly property var cached: ai.v && ai.app ? ai.v.iconCache[String(ai.app.id)] : undefined
            source: cached ? cached : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            sourceSize.width: 128
            sourceSize.height: 128
            visible: status === Image.Ready
            smooth: true
            mipmap: true
        }
        Rectangle {
            anchors.fill: parent
            visible: !img.visible
''', '''            readonly property var cached: ai.v && ai.app ? ai.v.iconCache[String(ai.app.id)] : undefined
            // our own tiles are plain files: no theme lookup, decoded at once
            readonly property string own: ai.app && String(ai.app.icon || "").charAt(0) === "/" ? "file://" + ai.app.icon + "?rev=" + (ai.v ? ai.v.iconRev : 0) : ""
            source: own !== "" ? own : cached ? cached : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: own === ""
            sourceSize.width: 128
            sourceSize.height: 128
            visible: status === Image.Ready
            smooth: true
            mipmap: ai.width < 60
        }
        Rectangle {
            anchors.fill: parent
            visible: img.status === Image.Error || (img.own === "" && img.cached === "")
'''),
]}
