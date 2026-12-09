// panacea-local motion v1
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell.Io
import "PkNav.js" as Nav

// Panacea kit - the picture viewer (MediaView's image mode, build 7; screens-r3 viewer.png).
// The picture straight on black; the folder's other pictures peek in at the sides (the chat
// carousel: hover nudges one in, a click / ← → / two fingers sideways go there). Four states,
// each with one white action: viewing (Crop), cropping (Save selection), text recognized (Copy
// text), zoomed (Crop). Controls inside: ‹ › zoom crop open × in the header.
// × / Esc goes back where the viewer was opened from (Files: same folder, scroll and the picture
// selected; the chat or another page: that page); opened from outside, it closes the island.
// screens-patch.py (mod_viewer) puts it into Panacea's MediaView.qml for pictures; video stays.
FocusScope {
    id: iv
    property var sys
    readonly property var t: sys.pk
    property string startPath: ""
    readonly property string script: sys.scriptDir + "/media.sh"

    // ---- the pictures of the folder: [{ path, size }]
    property var images: []
    property int index: 0
    readonly property int n: images.length
    readonly property var cur: images[index] || ({ path: startPath, size: 0 })
    readonly property string path: String(cur.path || "")
    readonly property string fileName: path.split("/").pop()
    readonly property string ext: fileName.indexOf(".") >= 0 ? fileName.split(".").pop().toLowerCase() : ""
    readonly property string dirOf: startPath.substring(0, Math.max(0, startPath.lastIndexOf("/"))) || "/"
    readonly property var exts: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "tif", "tiff", "avif", "jxl", "ico", "apng"]

    // ---- the picture's own size (ffprobe), for the header and the crop
    property real srcW: 0
    property real srcH: 0

    // ---- states
    readonly property bool cropMode: !!sys.mediaCrop
    property string ocrText: ""
    property bool ocrBusy: false
    property string note: ""             // "Recognizing text…", "No text found"...
    property string savedPath: ""
    property string saveDir: ""          // "" = next to the original
    property bool copied: false
    readonly property bool zoomed: zoom > 1.001
    readonly property string state_: cropMode ? "crop" : ocrText.length ? "text" : zoomed ? "zoom" : "view"

    // ---- zoom (1 = fit): the current picture's fitted rect scaled by `zoom`, its top-left at (panX, panY)
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    property bool everZoomed: false
    property bool panning: false

    // ---- the strip (the chat carousel's code)
    property real cursor: index
    property bool dragging: false
    property int hoverSide: 0
    property real raw: 0
    property real vel: 0

    // where to go back to (read once, after the shell has noted the page change)
    property var origin: null
    readonly property alias cropArea: cropBox

    implicitHeight: col.height
    focus: true

    // ------------------------------------------------------------------ the folder
    function setImages(list) {
        var idx = 0;
        for (var i = 0; i < list.length; i++) if (list[i].path === iv.startPath) { idx = i; break; }
        if (!list.length || list[idx].path !== iv.startPath) { list = [{ path: iv.startPath, size: 0 }]; idx = 0; }
        iv.images = list;
        iv.index = idx;
        iv.cursor = idx;
    }
    function isPicture(p) { var e = String(p).split(".").pop().toLowerCase(); return iv.exts.indexOf(e) >= 0; }
    FolderListModel {
        id: folder
        folder: iv.startPath.length && !iv.fromFiles ? "file://" + iv.dirOf : ""
        showDirs: false
        showHidden: true
        caseSensitive: false
        sortField: FolderListModel.Name
        nameFilters: iv.exts.map(function (e) { return "*." + e; })
        onStatusChanged: if (status === FolderListModel.Ready) iv.fromFolder()
        onCountChanged: if (status === FolderListModel.Ready) iv.fromFolder()
    }
    property bool fromFiles: false
    function fromFolder() {
        if (iv.fromFiles) return;
        var list = [];
        for (var i = 0; i < folder.count; i++)
            list.push({ path: String(folder.get(i, "filePath")), size: Number(folder.get(i, "fileSize")) || 0 });
        var keep = iv.path;
        iv.setImages(list);
        if (keep && keep !== iv.startPath) for (var j = 0; j < list.length; j++) if (list[j].path === keep) { iv.index = j; iv.cursor = j; }
    }
    function load() {
        var o = Nav.mediaOrigin;
        // Files hands over its own order (its sort, its pictures) with the picture it opened
        if (o && o.page === "files" && o.path === iv.startPath && o.list && o.list.length) {
            iv.fromFiles = true;
            iv.setImages(o.list);
        } else {
            iv.fromFiles = false;
            iv.setImages([{ path: iv.startPath, size: 0 }]);
            if (folder.status === FolderListModel.Ready) iv.fromFolder();
        }
    }
    function captureOrigin() {
        var o = Nav.mediaOrigin;
        if (o && o.page === "files" && o.path === iv.startPath && Date.now() - (o.t || 0) < 10000)
            iv.origin = { page: "files", dir: o.dir, y: o.y };
        else if (Nav.page === "media" && Nav.prevExpanded && Nav.prevPage && Nav.prevPage !== "media")
            iv.origin = { page: Nav.prevPage };
        else
            iv.origin = null;
        Nav.mediaOrigin = null;
    }
    onStartPathChanged: { load(); Qt.callLater(captureOrigin); }
    Component.onCompleted: { load(); Qt.callLater(captureOrigin); forceActiveFocus(); }

    function close() {
        var o = iv.origin;
        iv.sys.mediaCrop = false;
        if (o && o.page === "files") {
            Nav.filesRestore = { dir: o.dir, y: o.y, select: iv.path };
            iv.sys.filesStartDir = o.dir;
            iv.sys.page = "files";
        } else if (o && o.page) {
            iv.sys.page = o.page;
        } else {
            iv.sys.collapse();
        }
    }

    // ------------------------------------------------------------------ the current picture
    onPathChanged: {
        iv.resetZoom(); iv.everZoomed = false;
        iv.ocrText = ""; iv.note = ""; iv.savedPath = "";
        iv.srcW = 0; iv.srcH = 0;
        cropBox.clear();
        if (iv.sys.mediaCrop) iv.sys.mediaCrop = false;
        probeT.restart();
    }
    Timer { id: probeT; interval: 1; onTriggered: iv.probe() }
    Process {
        id: pProbe
        stdout: SplitParser {
            onRead: line => {
                var p = line.trim().split("|");
                if (p.length < 3) return;
                iv.srcW = parseInt(p[1]) || 0;
                iv.srcH = parseInt(p[2]) || 0;
            }
        }
    }
    function probe() {
        if (!iv.path) return;
        pProbe.running = false;
        pProbe.command = ["sh", "-c", iv.script + " probe \"$1\"", "_", iv.path];
        pProbe.running = true;
    }
    Process { id: pOpen }
    function openExternally() {
        pOpen.command = ["sh", "-c", iv.sys.scriptDir + "/files.sh open \"$1\"", "_", iv.path];
        pOpen.running = true;
        iv.sys.collapse();
    }

    function fmtSize(b) {
        if (!b) return "";
        if (b < 1024) return b + " B";
        if (b < 1048576) return Math.round(b / 1024) + " KB";
        return (b / 1048576).toFixed(b < 10485760 ? 1 : 0) + " MB";
    }

    // ------------------------------------------------------------------ browsing
    function go(target) {
        target = Math.max(0, Math.min(iv.n - 1, target));
        anim.stop(); anim.goal = target; anim.from = iv.cursor; anim.to = target;
        anim.duration = iv.t.still ? 0 : Math.max(180, Math.min(340, 340 * Math.abs(target - iv.cursor)));
        anim.start();
    }
    function step(d) { if (iv.n > 1 && !iv.cropMode) go(iv.index + d); }
    NumberAnimation {
        id: anim
        property int goal: 0
        target: iv; property: "cursor"; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve
        onFinished: { iv.index = goal; iv.cursor = iv.index; }
    }
    function rubber(x) { return 0.12 * (1 - Math.exp(-x * 4)); }
    function dragBy(px) {
        if (iv.cropMode) return;
        if (!dragging) { anim.stop(); dragging = true; raw = cursor; }
        var d = -px / stage.stepW;
        raw = Math.max(index - 1, Math.min(index + 1, raw + d));
        raw = Math.max(-1, Math.min(n, raw));
        cursor = raw < 0 ? -rubber(-raw) : raw > n - 1 ? n - 1 + rubber(raw - n + 1) : raw;
        vel = d;
    }
    function settle() {
        if (!dragging) return;
        dragging = false;
        var d = cursor - index, tgt = index;
        if (d > 0.18 || (d > 0.04 && vel > 0.012)) tgt = index + 1;
        else if (d < -0.18 || (d < -0.04 && vel < -0.012)) tgt = index - 1;
        go(tgt);
    }
    Timer { id: settleT; interval: 110; onTriggered: iv.settle() }

    // ------------------------------------------------------------------ zoom
    function resetZoom() { iv.zoom = 1; iv.panX = stage.fitX; iv.panY = stage.fitY; }
    function zoomAt(px, py, f) {
        if (iv.cropMode || stage.fitW <= 0) return;
        var z = Math.max(1, Math.min(16, iv.zoom * f));
        if (z > 1.001) iv.everZoomed = true;
        if (iv.zoom <= 1.001) { iv.panX = stage.fitX; iv.panY = stage.fitY; }
        var ux = (px - iv.panX) / iv.zoom, uy = (py - iv.panY) / iv.zoom;
        iv.zoom = z;
        if (z <= 1.001) { iv.resetZoom(); return; }
        iv.panTo(px - ux * z, py - uy * z);
    }
    function panTo(x, y) {   // keeps the picture on the stage (centred when it's smaller)
        var w = stage.width, h = stage.height, pw = stage.fitW * iv.zoom, ph = stage.fitH * iv.zoom;
        iv.panX = pw <= w ? (w - pw) / 2 : Math.min(0, Math.max(w - pw, x));
        iv.panY = ph <= h ? (h - ph) / 2 : Math.min(0, Math.max(h - ph, y));
        iv.panning = true; panT.restart();
    }
    Timer { id: panT; interval: 900; onTriggered: iv.panning = false }

    // ------------------------------------------------------------------ crop, text, copy
    function toggleCrop() {
        if (!iv.sys.mediaCrop) { iv.resetZoom(); iv.ocrText = ""; }
        iv.sys.mediaCropToggle();
        if (!iv.sys.mediaCrop) cropBox.clear();
    }
    function cropRegion() {   // the selection in the original's pixels, or null
        if (!iv.cropMode || !cropBox.valid || stage.fitW <= 0 || iv.srcW <= 0) return null;
        var k = iv.srcW / stage.fitW;
        var x = Math.round((cropBox.selX - stage.fitX) * k), y = Math.round((cropBox.selY - stage.fitY) * k);
        var w = Math.round(cropBox.selW * k), h = Math.round(cropBox.selH * k);
        x = Math.max(0, Math.min(x, iv.srcW - 2)); y = Math.max(0, Math.min(y, iv.srcH - 2));
        if (x + w > iv.srcW) w = iv.srcW - x;
        if (y + h > iv.srcH) h = iv.srcH - y;
        if (w < 8 || h < 8) return null;
        return { x: x, y: y, w: w, h: h };
    }
    Process {
        id: pSave
        stdout: SplitParser { onRead: line => { var s = line.trim(); if (s.length) iv.savedPath = s; } }
        onRunningChanged: if (!running) { iv.note = ""; if (iv.savedPath) { iv.sys.mediaCrop = false; cropBox.clear(); savedT.restart(); } }
    }
    Timer { id: savedT; interval: 6000; onTriggered: iv.savedPath = "" }
    function saveCrop() {
        var r = iv.cropRegion();
        if (!r || pSave.running) return;
        iv.note = "Saving…";
        iv.savedPath = "";
        pSave.command = ["sh", "-c", iv.script + " crop \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"", "_",
                         iv.path, String(r.x), String(r.y), String(r.w), String(r.h), iv.saveDir];
        pSave.running = true;
    }
    Process {
        id: pOcr
        stdout: StdioCollector {
            onStreamFinished: {
                iv.ocrBusy = false;
                var s = (text || "").trim();
                if (s.indexOf("ERROR_NOT_INSTALLED") === 0) { iv.note = "Install tesseract to recognize text"; noteT.restart(); }
                else if (!s.length) { iv.note = "No text found"; noteT.restart(); }
                else { iv.note = ""; iv.sys.mediaCrop = false; iv.resetZoom(); iv.ocrText = s; }
            }
        }
    }
    Timer { id: noteT; interval: 2500; onTriggered: if (!iv.ocrBusy && !pSave.running) iv.note = "" }
    function recognize() {
        if (iv.ocrBusy) return;
        iv.ocrBusy = true;
        iv.note = "Recognizing text…";
        var r = iv.cropMode && cropBox.valid ? iv.cropRegion() : null;
        pOcr.command = r ? ["bash", iv.sys.scriptDir + "/ocr.sh", iv.path, String(r.x), String(r.y), String(r.w), String(r.h)]
                         : ["bash", iv.sys.scriptDir + "/ocr.sh", iv.path];
        pOcr.running = false;
        pOcr.running = true;
    }
    Process { id: pCopy }
    Timer { id: copiedT; interval: 1300; onTriggered: iv.copied = false }
    function copyText() {
        var s = ocrEdit.selectedText.length ? ocrEdit.selectedText : iv.ocrText;
        pCopy.command = ["sh", "-c", "printf %s \"$1\" | wl-copy", "_", s];
        pCopy.running = true;
        iv.copied = true; copiedT.restart();
    }
    function copyImage() {
        pCopy.command = ["sh", "-c", 'wl-copy --type "$(file -b --mime-type "$1")" < "$1"', "_", iv.path];
        pCopy.running = true;
        iv.copied = true; copiedT.restart();
    }

    // ------------------------------------------------------------------ keys
    Keys.onPressed: e => {
        var k = e.key, ctrl = e.modifiers & Qt.ControlModifier;
        if (k === Qt.Key_Escape) {
            if (iv.cropMode) iv.toggleCrop();
            else if (iv.ocrText.length) iv.ocrText = "";
            else if (iv.zoomed) iv.resetZoom();
            else iv.close();
        } else if (ctrl && k === Qt.Key_C) {
            if (iv.ocrText.length) iv.copyText(); else iv.copyImage();
        } else if (k === Qt.Key_Left && !iv.zoomed) iv.step(-1);
        else if (k === Qt.Key_Right && !iv.zoomed) iv.step(1);
        else if (k === Qt.Key_Left) iv.panTo(iv.panX + 80, iv.panY);
        else if (k === Qt.Key_Right) iv.panTo(iv.panX - 80, iv.panY);
        else if (k === Qt.Key_Up && iv.zoomed) iv.panTo(iv.panX, iv.panY + 80);
        else if (k === Qt.Key_Down && iv.zoomed) iv.panTo(iv.panX, iv.panY - 80);
        else if (k === Qt.Key_Plus || k === Qt.Key_Equal) iv.zoomAt(stage.width / 2, stage.height / 2, 1.25);
        else if (k === Qt.Key_Minus || k === Qt.Key_Underscore) iv.zoomAt(stage.width / 2, stage.height / 2, 0.8);
        else if (k === Qt.Key_0) iv.resetZoom();
        else if (k === Qt.Key_C) iv.toggleCrop();
        else if (k === Qt.Key_T) iv.recognize();
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && iv.cropMode) iv.saveCrop();
        else if (k === Qt.Key_Home) iv.go(0);
        else if (k === Qt.Key_End) iv.go(iv.n - 1);
        else return;
        e.accepted = true;
    }

    // ================================================================== layout
    Column {
        id: col
        width: parent.width
        spacing: iv.t.s3

        // ---- header: name + facts; ‹ › zoom crop open ×
        Item {
            width: parent.width; height: 40
            Column {
                x: iv.t.side; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - tools.width - iv.t.s3
                spacing: 2
                Text {
                    width: parent.width; elide: Text.ElideMiddle
                    text: iv.fileName
                    color: iv.t.fg
                    font { family: iv.t.font; pixelSize: iv.t.tEmph; weight: Font.DemiBold }
                }
                Row {
                    spacing: 6
                    PkIcon { sys: iv.sys; visible: iv.savedPath.length > 0; name: "check"; size: 14; color: iv.t.soft
                             anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        width: Math.min(implicitWidth, col.width - 260); elide: Text.ElideMiddle
                        text: iv.note.length ? iv.note
                            : iv.savedPath.length ? "Saved to " + iv.savedPath.replace(/^\/home\/[^\/]+/, "~")
                            : [iv.n > 1 ? (iv.index + 1) + " / " + iv.n : "",
                               iv.srcW > 0 ? iv.srcW + " × " + iv.srcH : "",
                               iv.ext.toUpperCase(), iv.fmtSize(iv.cur.size)].filter(function (s) { return s; }).join("  ·  ")
                        color: iv.savedPath.length ? iv.t.soft : iv.t.muted
                        font { family: iv.t.font; pixelSize: iv.t.tCaption }
                    }
                }
            }
            Row {
                id: tools
                anchors.right: parent.right; anchors.rightMargin: iv.t.side - 7   // the glyphs end on the side rule
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                PkIconButton { sys: iv.sys; visible: iv.n > 1; icon: "caret-left"; size: iv.t.iMd
                               enabled: iv.index > 0 && !iv.cropMode; onClicked: iv.step(-1) }
                PkIconButton { sys: iv.sys; visible: iv.n > 1; icon: "caret-right"; size: iv.t.iMd
                               enabled: iv.index < iv.n - 1 && !iv.cropMode; onClicked: iv.step(1) }
                Item { visible: iv.n > 1; width: iv.t.s2; height: 1 }
                PkIconButton { sys: iv.sys; icon: iv.zoomed ? "magnifying-glass-minus" : "magnifying-glass-plus"; size: iv.t.iMd
                               selected: iv.zoomed; enabled: !iv.cropMode
                               onClicked: iv.zoomed ? iv.resetZoom() : iv.zoomAt(stage.width / 2, stage.height / 2, 2) }
                PkIconButton { sys: iv.sys; icon: "crop"; size: iv.t.iMd; selected: iv.cropMode; onClicked: iv.toggleCrop() }
                PkIconButton { sys: iv.sys; icon: "arrow-square-out"; size: iv.t.iMd; onClicked: iv.openExternally() }
                PkIconButton { sys: iv.sys; icon: "x"; size: iv.t.iMd; onClicked: iv.close() }
            }
        }

        // ---- the stage: the strip of pictures on black
        Item {
            id: stage
            width: parent.width
            height: Math.max(160, Math.round(iv.sys.mediaStageH || 480) - (iv.ocrText.length ? ocrBox.height + iv.t.s3 : 0))
            clip: true
            readonly property real peek: iv.n > 1 ? 22 : 0
            readonly property real gap: iv.n > 1 ? 10 : 0
            readonly property real boxW: width - 2 * (peek + gap)
            readonly property real stepW: Math.max(1, boxW + gap)
            property real nudgeL: iv.hoverSide < 0 ? 14 : 0
            property real nudgeR: iv.hoverSide > 0 ? 14 : 0
            Behavior on nudgeL { SpringAnimation { spring: 4; damping: 0.32; epsilon: 0.2 } }
            Behavior on nudgeR { SpringAnimation { spring: 4; damping: 0.32; epsilon: 0.2 } }
            // the current picture's fitted rect on the stage (crop and zoom work in it)
            property real natW: 0
            property real natH: 0
            readonly property real fit: natW > 0 && natH > 0 ? Math.min(boxW / natW, height / natH, 2) : 0
            readonly property real fitW: natW * fit
            readonly property real fitH: natH * fit
            readonly property real fitX: peek + gap + (boxW - fitW) / 2
            readonly property real fitY: (height - fitH) / 2
            onFitXChanged: if (!iv.zoomed) iv.panX = fitX
            onFitYChanged: if (!iv.zoomed) iv.panY = fitY

            Repeater {
                model: iv.n
                delegate: Item {
                    id: cell
                    required property int index
                    readonly property real d: index - iv.cursor
                    readonly property real ad: Math.min(1, Math.abs(d))
                    readonly property bool isCur: index === iv.index
                    readonly property bool near: Math.abs(d) < 1.6
                    readonly property bool hov: (iv.hoverSide < 0 && index === iv.index - 1) || (iv.hoverSide > 0 && index === iv.index + 1)
                    readonly property string src: near ? "file://" + String((iv.images[index] || {}).path || "") : ""
                    readonly property bool animated: /\.(gif|apng)$/i.test(src)
                    visible: near && !(isCur && iv.zoomed && full.status === Image.Ready)
                    width: stage.boxW; height: stage.height
                    x: stage.peek + stage.gap + d * stage.stepW
                       + (index === iv.index - 1 ? stage.nudgeL : index === iv.index + 1 ? -stage.nudgeR : 0)
                    opacity: hov ? 0.85 : 1 - 0.55 * ad
                    Behavior on opacity { enabled: !iv.dragging && !anim.running; NumberAnimation { duration: iv.t.dFast } }
                    scale: 1 - 0.05 * ad
                    transformOrigin: d < 0 ? Item.Right : d > 0 ? Item.Left : Item.Center   // the tip stays at the edge
                    Image {
                        id: img
                        visible: !cell.animated
                        source: cell.animated ? "" : cell.src
                        asynchronous: true; cache: true; smooth: true; mipmap: true
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(stage.width * 1.5, stage.height * 1.5)
                        readonly property real natW: implicitWidth > 0 ? implicitWidth : 1
                        readonly property real natH: implicitHeight > 0 ? implicitHeight : 1
                        width: cell.isCur && stage.fitW > 0 ? stage.fitW * iv.zoom : natW * Math.min(cell.width / natW, cell.height / natH, 2)
                        height: cell.isCur && stage.fitH > 0 ? stage.fitH * iv.zoom : natH * Math.min(cell.width / natW, cell.height / natH, 2)
                        // neighbours lean toward the middle so their tip shows; the current one follows the zoom
                        // (relative to the cell's resting place, so it slides with the strip)
                        x: cell.isCur ? iv.panX - stage.peek - stage.gap : (cell.width - width) * (0.5 - 0.5 * Math.max(-1, Math.min(1, cell.d)))
                        y: cell.isCur ? iv.panY : (cell.height - height) / 2
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: iv.t.dBase } }
                        onStatusChanged: if (cell.isCur && status === Image.Ready) cell.report()
                    }
                    AnimatedImage {
                        id: aimg
                        visible: cell.animated
                        source: cell.animated ? cell.src : ""
                        playing: cell.isCur && visible
                        cache: true; smooth: true
                        readonly property real natW: implicitWidth > 0 ? implicitWidth : 1
                        readonly property real natH: implicitHeight > 0 ? implicitHeight : 1
                        width: cell.isCur && stage.fitW > 0 ? stage.fitW * iv.zoom : natW * Math.min(cell.width / natW, cell.height / natH, 2)
                        height: cell.isCur && stage.fitH > 0 ? stage.fitH * iv.zoom : natH * Math.min(cell.width / natW, cell.height / natH, 2)
                        x: cell.isCur ? iv.panX - stage.peek - stage.gap : (cell.width - width) * (0.5 - 0.5 * Math.max(-1, Math.min(1, cell.d)))
                        y: cell.isCur ? iv.panY : (cell.height - height) / 2
                        onStatusChanged: if (cell.isCur && status === AnimatedImage.Ready) cell.report()
                    }
                    // the current picture tells the stage its shape (aspect ratio is all the fit needs)
                    function report() {
                        var w = cell.animated ? aimg.implicitWidth : img.implicitWidth, h = cell.animated ? aimg.implicitHeight : img.implicitHeight;
                        if (w > 0 && h > 0) { stage.natW = w; stage.natH = h; if (!iv.zoomed) { iv.panX = stage.fitX; iv.panY = stage.fitY; } }
                    }
                    onIsCurChanged: if (isCur) report()
                    Text {
                        anchors.centerIn: parent
                        visible: cell.isCur && img.status === Image.Error
                        text: "Can't show this picture"; color: iv.t.muted
                        font { family: iv.t.font; pixelSize: iv.t.tLabel }
                    }
                }
            }
            // zoomed in: the original at full resolution over the fitted copy
            Image {
                id: full
                visible: iv.zoomed && status === Image.Ready
                source: iv.everZoomed && !/\.(gif|apng|svg)$/i.test(iv.path) ? "file://" + iv.path : ""
                asynchronous: true; cache: false; smooth: true; mipmap: true
                x: iv.panX; y: iv.panY
                width: stage.fitW * iv.zoom; height: stage.fitH * iv.zoom
            }

            // at fit size: swipe / drag / wheel / double click over the whole stage; zoomed: pan
            MouseArea {
                id: touch
                anchors.fill: parent
                enabled: !iv.cropMode
                hoverEnabled: true
                preventStealing: true
                cursorShape: iv.zoomed ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                property real px: 0
                property real lx: 0
                property real ly: 0
                property bool moved: false
                property int axis: 0
                onPressed: m => { px = m.x; lx = m.x; ly = m.y; moved = false; iv.forceActiveFocus(); }
                onPositionChanged: m => {
                    if (!pressed) return;
                    if (iv.zoomed) { iv.panTo(iv.panX + m.x - lx, iv.panY + m.y - ly); lx = m.x; ly = m.y; return; }
                    if (!moved && Math.abs(m.x - px) > 6) moved = true;
                    if (moved) { iv.dragBy(m.x - lx); lx = m.x; }
                }
                onReleased: if (moved) iv.settle()
                onDoubleClicked: m => { if (iv.zoomed) iv.resetZoom(); else iv.zoomAt(m.x, m.y, 3); }
                // a touchpad: two fingers sideways browse (fit) or pan (zoomed); a mouse wheel, or Ctrl + either, zooms
                onWheel: w => {
                    var pad = w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0 || (w.device && w.device.type === PointerDevice.TouchPad);
                    if (pad && !(w.modifiers & Qt.ControlModifier)) {
                        var dx = w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0 ? w.pixelDelta.x : w.angleDelta.x / 4;
                        var dy = w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0 ? w.pixelDelta.y : w.angleDelta.y / 4;
                        if (iv.zoomed) { iv.panTo(iv.panX + dx * 1.5, iv.panY + dy * 1.5); w.accepted = true; return; }
                        if (!settleT.running && !iv.dragging) axis = Math.abs(dx) >= Math.abs(dy) ? 1 : 2;
                        if (axis === 1 && iv.n > 1) iv.dragBy(dx);
                        settleT.restart();
                    } else {
                        var d = w.angleDelta.y || w.pixelDelta.y;
                        if (d) iv.zoomAt(w.x, w.y, Math.pow(1.0015, d));
                    }
                    w.accepted = true;
                }
                PinchHandler {   // touchpad pinch
                    target: null
                    acceptedDevices: PointerDevice.TouchPad | PointerDevice.TouchScreen
                    property real last: 1
                    onActiveChanged: last = 1
                    onActiveScaleChanged: { iv.zoomAt(centroid.position.x, centroid.position.y, activeScale / last); last = activeScale; }
                }
            }

            // the neighbours' tips: hover nudges one in, a click goes there
            Repeater {
                model: iv.n > 1 ? [-1, 1] : []
                delegate: MouseArea {
                    required property var modelData
                    readonly property bool has: iv.index + modelData >= 0 && iv.index + modelData < iv.n
                    visible: has && !iv.zoomed && !iv.cropMode
                    x: modelData < 0 ? 0 : stage.width - width
                    width: stage.peek + stage.gap; height: stage.height
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: iv.hoverSide = containsMouse ? modelData : (iv.hoverSide === modelData ? 0 : iv.hoverSide)
                    onVisibleChanged: if (!visible && iv.hoverSide === modelData) iv.hoverSide = 0
                    onClicked: iv.step(modelData)
                    onWheel: w => { w.accepted = false; }
                }
            }

            // ---- zoomed: how far in (a quiet tag on the picture) and a mini-map while panning
            Rectangle {
                visible: iv.zoomed
                anchors { right: parent.right; top: parent.top; margins: iv.t.s2 }
                height: 22; radius: 11; width: zTag.implicitWidth + 16
                color: iv.t.scrim
                Text { id: zTag; anchors.centerIn: parent; text: Math.round(iv.zoom * 100) + " %"; color: iv.t.fg
                       font { family: iv.t.font; pixelSize: iv.t.tCaption; weight: Font.DemiBold } }
            }
            PkSquircle {
                id: mini
                readonly property real mw: 96
                readonly property real mh: stage.fitW > 0 ? Math.max(24, Math.min(72, mw * stage.fitH / stage.fitW)) : 48
                visible: iv.zoomed && iv.panning
                anchors { right: parent.right; bottom: parent.bottom; margins: iv.t.s2 }
                width: mw + 8; height: mh + 8; radius: 6
                color: iv.t.scrim
                Image {
                    id: miniImg
                    x: 4; y: 4; width: mini.mw; height: mini.mh
                    source: mini.visible ? "file://" + iv.path : ""
                    sourceSize: Qt.size(192, 144); fillMode: Image.Stretch; asynchronous: true; opacity: 0.8
                }
                Rectangle {   // the part on screen
                    readonly property real k: mini.mw / Math.max(1, stage.fitW * iv.zoom)
                    readonly property real kh: mini.mh / Math.max(1, stage.fitH * iv.zoom)
                    x: 4 + Math.max(0, -iv.panX) * k; y: 4 + Math.max(0, -iv.panY) * kh
                    width: Math.min(mini.mw, stage.width * k); height: Math.min(mini.mh, stage.height * kh)
                    color: "transparent"; border.color: iv.t.fg; border.width: 1.5; radius: 2
                }
            }

            // ---- cropping: outside dims, white corner handles, faint thirds, the size as a quiet tag
            Item {
                id: cropBox
                anchors.fill: parent
                visible: iv.cropMode
                property real selX: 0
                property real selY: 0
                property real selW: 0
                property real selH: 0
                readonly property bool valid: selW > 8 && selH > 8
                function clear() { selW = 0; selH = 0; }
                readonly property real l0: stage.fitX
                readonly property real t0: stage.fitY
                readonly property real r0: stage.fitX + stage.fitW
                readonly property real b0: stage.fitY + stage.fitH
                readonly property color dim: Qt.rgba(0, 0, 0, 0.6)

                Rectangle { visible: !cropBox.valid; x: cropBox.l0; y: cropBox.t0; width: stage.fitW; height: stage.fitH; color: cropBox.dim }
                Repeater {
                    model: cropBox.valid ? 4 : 0
                    Rectangle {
                        required property int index
                        color: cropBox.dim
                        x: index === 3 ? cropBox.selX + cropBox.selW : cropBox.l0
                        y: index === 0 ? cropBox.t0 : index === 1 ? cropBox.selY + cropBox.selH : cropBox.selY
                        width: index < 2 ? stage.fitW : index === 2 ? cropBox.selX - cropBox.l0 : cropBox.r0 - cropBox.selX - cropBox.selW
                        height: index === 0 ? cropBox.selY - cropBox.t0 : index === 1 ? cropBox.b0 - cropBox.selY - cropBox.selH : cropBox.selH
                    }
                }
                Item {
                    visible: cropBox.valid
                    x: cropBox.selX; y: cropBox.selY; width: cropBox.selW; height: cropBox.selH
                    Repeater {   // thirds
                        model: 4
                        Rectangle {
                            required property int index
                            readonly property bool vert: index < 2
                            x: vert ? Math.round(parent.width * (index + 1) / 3) : 0
                            y: vert ? 0 : Math.round(parent.height * (index - 1) / 3)
                            width: vert ? 1 : parent.width; height: vert ? parent.height : 1
                            color: iv.t.faint
                        }
                    }
                    Repeater {   // corner handles: two bars each, a soft dark shadow under the white
                        model: 8
                        Item {
                            required property int index
                            readonly property int c: Math.floor(index / 2)          // 0 nw, 1 ne, 2 sw, 3 se
                            readonly property bool horiz: index % 2 === 0
                            readonly property bool atRight: c === 1 || c === 3
                            readonly property bool atBottom: c >= 2
                            readonly property real len: Math.min(18, Math.min(parent.width, parent.height) / 2)
                            width: horiz ? len : 3; height: horiz ? 3 : len
                            x: atRight ? parent.width - width + 1.5 : -1.5
                            y: atBottom ? parent.height - height + 1.5 : -1.5
                            Rectangle { x: 0.5; y: 1; width: parent.width; height: parent.height; radius: 1.5; color: Qt.rgba(0, 0, 0, 0.45) }
                            Rectangle { anchors.fill: parent; radius: 1.5; color: iv.t.fg }
                        }
                    }
                }
                Rectangle {   // the size, quietly, above the selection
                    readonly property var r: iv.cropMode && cropBox.valid ? iv.cropRegion() : null
                    visible: r !== null
                    x: Math.max(4, Math.min(stage.width - width - 4, cropBox.selX))
                    y: cropBox.selY - height - 6 >= 4 ? cropBox.selY - height - 6 : cropBox.selY + 6
                    height: 20; radius: 10; width: sizeTag.implicitWidth + 14
                    color: iv.t.scrim
                    Text { id: sizeTag; anchors.centerIn: parent; text: parent.r ? parent.r.w + " × " + parent.r.h : ""
                           color: iv.t.soft; font { family: iv.t.font; pixelSize: iv.t.tCaption } }
                }
                // the selection stays until reset: drag it, or pull a corner; a new drag outside starts over
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    property string mode: ""
                    property real ax: 0
                    property real ay: 0
                    property real ox: 0
                    property real oy: 0
                    function cx(x) { return Math.max(cropBox.l0, Math.min(cropBox.r0, x)); }
                    function cy(y) { return Math.max(cropBox.t0, Math.min(cropBox.b0, y)); }
                    function hitTest(x, y) {
                        if (!cropBox.valid) return "new";
                        var r = 18, l = cropBox.selX, t = cropBox.selY, rr = l + cropBox.selW, b = t + cropBox.selH;
                        if (Math.abs(x - l) < r && Math.abs(y - t) < r) return "nw";
                        if (Math.abs(x - rr) < r && Math.abs(y - t) < r) return "ne";
                        if (Math.abs(x - l) < r && Math.abs(y - b) < r) return "sw";
                        if (Math.abs(x - rr) < r && Math.abs(y - b) < r) return "se";
                        if (x > l && x < rr && y > t && y < b) return "move";
                        return "new";
                    }
                    cursorShape: {
                        var m = hitTest(mouseX, mouseY);
                        return m === "move" ? Qt.SizeAllCursor : m === "nw" || m === "se" ? Qt.SizeFDiagCursor
                             : m === "ne" || m === "sw" ? Qt.SizeBDiagCursor : Qt.CrossCursor;
                    }
                    onPressed: m => {
                        iv.forceActiveFocus();
                        mode = hitTest(m.x, m.y);
                        ax = cx(m.x); ay = cy(m.y); ox = cropBox.selX; oy = cropBox.selY;
                        if (mode === "new") cropBox.clear();
                    }
                    onDoubleClicked: { cropBox.clear(); mode = ""; }
                    onPositionChanged: m => {
                        if (!pressed || !mode.length) return;
                        var mx = cx(m.x), my = cy(m.y);
                        if (mode === "new") {
                            cropBox.selX = Math.min(ax, mx); cropBox.selY = Math.min(ay, my);
                            cropBox.selW = Math.abs(mx - ax); cropBox.selH = Math.abs(my - ay);
                        } else if (mode === "move") {
                            cropBox.selX = Math.max(cropBox.l0, Math.min(cropBox.r0 - cropBox.selW, ox + m.x - ax));
                            cropBox.selY = Math.max(cropBox.t0, Math.min(cropBox.b0 - cropBox.selH, oy + m.y - ay));
                        } else {
                            var l = cropBox.selX, t = cropBox.selY, r = l + cropBox.selW, b = t + cropBox.selH;
                            if (mode === "nw")      { l = Math.min(mx, r - 16); t = Math.min(my, b - 16); }
                            else if (mode === "ne") { r = Math.max(mx, l + 16); t = Math.min(my, b - 16); }
                            else if (mode === "sw") { l = Math.min(mx, r - 16); b = Math.max(my, t + 16); }
                            else if (mode === "se") { r = Math.max(mx, l + 16); b = Math.max(my, t + 16); }
                            cropBox.selX = l; cropBox.selY = t; cropBox.selW = r - l; cropBox.selH = b - t;
                        }
                    }
                    onReleased: mode = ""
                }
            }
        }

        // ---- text recognized: the text on black, selectable
        Item {
            id: ocrBox
            visible: iv.ocrText.length > 0
            width: parent.width
            height: visible ? ocrHead.height + iv.t.s2 + Math.min(150, ocrEdit.contentHeight + 4) : 0
            Item {
                id: ocrHead
                width: parent.width; height: 16
                Text { x: iv.t.side; anchors.verticalCenter: parent.verticalCenter
                       text: "Recognized text  ·  " + iv.ocrText.split("\n").filter(function (l) { return l.trim().length; }).length + " lines"
                       color: iv.t.muted; font { family: iv.t.font; pixelSize: iv.t.tCaption } }
                Text { anchors.right: parent.right; anchors.rightMargin: iv.t.side; anchors.verticalCenter: parent.verticalCenter
                       text: "select to copy a part"; color: iv.t.faint; font { family: iv.t.font; pixelSize: iv.t.tCaption } }
            }
            Flickable {
                id: ocrFlick
                x: iv.t.side; y: ocrHead.height + iv.t.s2
                width: parent.width - 2 * iv.t.side; height: parent.height - y
                contentHeight: ocrEdit.contentHeight + 4
                clip: true
                boundsBehavior: Flickable.DragAndOvershootBounds
                PkRubber {}
                TextEdit {
                    id: ocrEdit
                    width: ocrFlick.width
                    text: iv.ocrText
                    readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap
                    color: iv.t.fg; selectionColor: iv.t.selectionAccent; selectedTextColor: iv.t.fg
                    font { family: iv.t.font; pixelSize: iv.t.tBody }
                }
            }
        }

        // ---- the bar: hints / zoom / Where on the left, the actions and the one white pill on the right
        Item {
            id: bar
            width: parent.width; height: 34
            Row {   // left
                x: iv.t.side
                anchors.verticalCenter: parent.verticalCenter
                spacing: iv.t.s3
                // viewing: key hints, plain text
                Repeater {
                    model: iv.state_ === "view" ? [["Scroll", "zoom"], ["Double-click", "3×"], ["C", "crop"]].concat(iv.n > 1 ? [["← →", "browse"]] : []) : []
                    delegate: Row {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Text { text: modelData[0]; color: iv.t.soft; font { family: iv.t.font; pixelSize: iv.t.tCaption; weight: Font.DemiBold } }
                        Text { text: modelData[1]; color: iv.t.muted; font { family: iv.t.font; pixelSize: iv.t.tCaption } }
                    }
                }
            }
            Row {   // zoomed: − 300 % + Fit
                visible: iv.state_ === "zoom"
                x: iv.t.side - 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                PkIconButton { sys: iv.sys; icon: "minus"; size: 16; onClicked: iv.zoomAt(stage.width / 2, stage.height / 2, 0.8) }
                Text { width: 52; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
                       text: Math.round(iv.zoom * 100) + " %"; color: iv.t.fg
                       font { family: iv.t.font; pixelSize: iv.t.tLabel; weight: Font.DemiBold } }
                PkIconButton { sys: iv.sys; icon: "plus"; size: 16; onClicked: iv.zoomAt(stage.width / 2, stage.height / 2, 1.25) }
                Item { width: iv.t.s1; height: 1 }
                PkTextButton { sys: iv.sys; text: "Fit"; anchors.verticalCenter: parent.verticalCenter; onClicked: iv.resetZoom() }
                Item { width: iv.t.s3; height: 1 }
                Repeater {
                    model: bar.width > 640 ? [["Drag", "pan"], ["Esc", "fit"]] : []
                    delegate: Row {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        rightPadding: iv.t.s3
                        spacing: 5
                        Text { text: modelData[0]; color: iv.t.soft; font { family: iv.t.font; pixelSize: iv.t.tCaption; weight: Font.DemiBold } }
                        Text { text: modelData[1]; color: iv.t.muted; font { family: iv.t.font; pixelSize: iv.t.tCaption } }
                    }
                }
            }
            Row {   // cropping: Where (a pop-up) or the hint
                visible: iv.state_ === "crop"
                x: iv.t.side - 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: iv.t.s3
                PkMenuSelect {
                    sys: iv.sys
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Where"
                    options: [{ id: "", text: "Next to original" }, "~/Videos", "~/Pictures", "~/Desktop"]
                    value: iv.saveDir
                    onPicked: id => iv.saveDir = id
                }
                Text { visible: !cropBox.valid; anchors.verticalCenter: parent.verticalCenter
                       text: "Drag over the picture to select"; color: iv.t.muted
                       font { family: iv.t.font; pixelSize: iv.t.tCaption } }
            }
            Row {   // right: text actions, then the one white pill reaching out to the inset
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: iv.t.s1
                PkTextButton { sys: iv.sys; visible: iv.state_ === "crop"; text: "Cancel"; anchors.verticalCenter: parent.verticalCenter
                               onClicked: iv.toggleCrop() }
                PkTextButton { sys: iv.sys; visible: iv.state_ === "text"; text: "Done"; anchors.verticalCenter: parent.verticalCenter
                               onClicked: iv.ocrText = "" }
                PkTextButton { sys: iv.sys; visible: iv.state_ !== "text"; icon: "text-t"; anchors.verticalCenter: parent.verticalCenter
                               text: iv.ocrBusy ? "Recognizing…" : iv.state_ === "crop" ? "Text from area" : "Recognize text"
                               enabled: !iv.ocrBusy && (iv.state_ !== "crop" || cropBox.valid)
                               onClicked: iv.recognize() }
                Item { width: iv.t.s1; height: 1 }
                PkButton {
                    sys: iv.sys; kind: "primary"
                    anchors.verticalCenter: parent.verticalCenter
                    icon: iv.state_ === "text" ? (iv.copied ? "check" : "copy") : iv.state_ === "crop" ? "" : "crop"
                    text: iv.state_ === "text" ? (iv.copied ? "Copied" : "Copy text") : iv.state_ === "crop" ? (pSave.running ? "Saving…" : "Save selection") : "Crop"
                    enabled: iv.state_ !== "crop" || (cropBox.valid && !pSave.running)
                    onClicked: iv.state_ === "text" ? iv.copyText() : iv.state_ === "crop" ? iv.saveCrop() : iv.toggleCrop()
                }
            }
        }
    }
}
