# screens-patch module: the picture viewer (build 7, task 2).
# MediaView.qml: pictures are drawn by ui/PkImageViewer.qml (the r3 viewer: viewing / cropping /
# text recognized / zoomed, the folder's other pictures as a carousel, controls inside, and × goes
# back where it came from); video keeps Panacea's player as it is. Panacea's own image items stop
# loading pictures (they're hidden under the new viewer).
# FilesView.qml: before it opens a picture it notes where it was (PkNav.js: folder, scroll, its
# order of the folder's pictures), and when the viewer sends you back it opens that folder at that
# scroll with the picture selected. Only these two places; other modules restyle the rest.

TAG = "panacea-local screens patch: viewer"

COPY = ["PkNav.js", "PkImageViewer.qml"]

NEEDS = {"MediaView.qml": "panacea-local portal patch",
         "FilesView.qml": "panacea-local portal patch"}

PATCHES = {
    "MediaView.qml": [
        ("    implicitHeight: col.implicitHeight\n",
         "    implicitHeight: view.isVideo ? col.implicitHeight : imgViewer.implicitHeight   // " + TAG + "\n"),
        ("    ColumnLayout {\n        id: col\n        width: parent.width\n        spacing: 12\n",
         "    // " + TAG + ": pictures in the island's own viewer (ui/PkImageViewer.qml)\n"
         "    PkImageViewer {\n"
         "        id: imgViewer\n"
         "        visible: !view.isVideo\n"
         "        enabled: visible\n"
         "        focus: !view.isVideo\n"
         "        width: parent.width\n"
         "        sys: view.sys\n"
         "        startPath: view.isVideo ? \"\" : view.path\n"
         "    }\n\n"
         "    ColumnLayout {\n        id: col\n        visible: view.isVideo   // " + TAG + "\n        width: parent.width\n        spacing: 12\n"),
        ('                source: (!view.isVideo && view.isAnimated) ? "file://" + view.path : ""\n',
         '                source: ""   // ' + TAG + ': PkImageViewer draws pictures\n'),
        ('                source: (!view.isVideo && !view.isAnimated) ? "file://" + view.path : ""\n',
         '                source: ""   // ' + TAG + '\n'),
        ('                source: (view.everZoomed && !view.isVideo && !view.isAnimated) ? "file://" + view.path : ""\n',
         '                source: ""   // ' + TAG + '\n'),
    ],
    "FilesView.qml": [
        ("import Quickshell.Io\n",
         "import Quickshell.Io\nimport \"PkNav.js\" as Nav   // " + TAG + "\n"),
        ("        if (!view.dir.length && view.sys.filesStartDir.length) {\n"
         "            view.dir = view.sys.filesStartDir;\n"
         "            view.sys.filesStartDir = \"\";\n",
         "        if (!view.dir.length && view.sys.filesStartDir.length) {\n"
         "            view.dir = view.sys.filesStartDir;\n"
         "            view.sys.filesStartDir = \"\";\n"
         "            // " + TAG + ": back from the picture viewer - same scroll, that picture selected\n"
         "            var back = Nav.filesRestore;\n"
         "            Nav.filesRestore = null;\n"
         "            if (back && back.dir === view.dir) {\n"
         "                view.silentReload = true; view.keepName = \"\"; view.keepY = back.y || 0;\n"
         "                view.focusName = String(back.select || \"\").split(\"/\").pop();\n"
         "            }\n"),
        ("        if (view.isMedia(e)) { view.sys.openMedia(full); return; }\n",
         "        if (view.isMedia(e)) {   // " + TAG + ": note where we are, so × in the viewer comes back here\n"
         "            if (String(e.eMime).indexOf(\"image/\") === 0) {\n"
         "                var pics = [];\n"
         "                for (var pi = 0; pi < rawEntries.count; pi++) {\n"
         "                    var pe = rawEntries.get(pi);\n"
         "                    if (pe.eType !== \"d\" && String(pe.eMime).indexOf(\"image/\") === 0)\n"
         "                        pics.push({ eType: pe.eType, eName: pe.eName, eSize: pe.eSize, eTime: pe.eTime, eMime: pe.eMime });\n"
         "                }\n"
         "                pics.sort(view.compare);\n"
         "                var base = view.dir === \"/\" ? \"\" : view.dir;\n"
         "                Nav.mediaOrigin = { page: \"files\", dir: view.dir, path: full, t: Date.now(),\n"
         "                                    y: view.mode === \"grid\" ? grid.contentY : list.contentY,\n"
         "                                    list: pics.map(function (p) { return { path: base + \"/\" + p.eName, size: p.eSize }; }) };\n"
         "            } else Nav.mediaOrigin = { page: \"files\", dir: view.dir, path: full, t: Date.now(),\n"
         "                                       y: view.mode === \"grid\" ? grid.contentY : list.contentY };\n"
         "            view.sys.openMedia(full); return;\n"
         "        }\n"),
    ],
}
