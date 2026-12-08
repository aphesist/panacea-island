import QtQuick
import "../ui/PkSquircle.js" as Sq

// app-icons.py's painter: one 512 px tile per job, the kit's G2 corners (radius 0.225, smoothing 0.6).
//   qml6 app-icons.qml -- jobs.json
Item {
    id: root
    width: 512; height: 512
    property var jobs: []
    property int n: -1
    property string raster: ""
    function next() {
        n += 1;
        if (n >= jobs.length) { Qt.quit(); return; }
        raster = "";
        img.source = "";
        img.source = "file://" + jobs[n].src;
        if (img.status === Image.Ready) grabLater.restart();
    }
    Component.onCompleted: {
        var x = new XMLHttpRequest();
        x.open("GET", "file://" + Qt.application.arguments[Qt.application.arguments.length - 1], false);
        x.send();
        jobs = JSON.parse(x.responseText);
        next();
    }
    // the artwork at 512 px (vectors rasterised there), saved so the canvas can read its pixels
    Image { id: img; width: 512; height: 512; sourceSize: Qt.size(512, 512); fillMode: Image.PreserveAspectFit; asynchronous: false
        onStatusChanged: if (status === Image.Ready) grabLater.restart(); else if (status === Image.Error) { console.log("app-icons: cannot read " + source); root.next(); } }
    Timer { id: grabLater; interval: 30; onTriggered: img.grabToImage(function (r) {
        var tmp = root.jobs[root.n].out + ".raster.png";
        r.saveToFile(tmp);
        root.raster = "file://" + tmp;
        if (cv.isImageLoaded(root.raster)) cv.requestPaint(); else cv.loadImage(root.raster);
    }) }
    Canvas {
        id: cv
        anchors.fill: parent
        renderTarget: Canvas.Image
        onImageLoaded: requestPaint()
        onPaint: {
            if (root.n < 0 || root.n >= root.jobs.length || !root.raster || !isImageLoaded(root.raster)) return;
            var j = root.jobs[root.n], c = getContext("2d"), W = 512;
            // the artwork's own bounds (many icons carry padding of their own)
            c.reset(); c.clearRect(0, 0, W, W);
            var dw = W, dh = W;
            c.drawImage(root.raster, (W - dw) / 2, (W - dh) / 2, dw, dh);
            var d = c.getImageData(0, 0, W, W).data, x0 = W, y0 = W, x1 = 0, y1 = 0, solid = 0, lum = 0, seen = 0;
            for (var y = 0; y < W; y += 2) for (var x = 0; x < W; x += 2) {
                var i = (y * W + x) * 4;
                if (d[i + 3] < 128) continue;
                solid += 1;
                lum += 0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2]; seen += 1;
                if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
            }
            if (!seen) { console.log("app-icons: empty " + j.src); save(j.out); Qt.callLater(root.next); return; }
            var bw = x1 - x0 + 2, bh = y1 - y0 + 2;
            var full = j.mode === "full" || (j.mode === "auto" && solid * 4 / (bw * bh) > 0.9 && Math.abs(bw / bh - 1) < 0.08);
            var bg = j.bg || (lum / seen > 190 ? "#1c1c1e" : "#f5f5f7");

            c.reset(); c.clearRect(0, 0, W, W);
            var p = Sq.path(W, W, W * 0.225, W * 0.225, W * 0.225, W * 0.225, 0.6, 0);
            c.beginPath(); c.moveTo(p[0].x, p[0].y);
            for (var k = 1; k < p.length; k++) c.lineTo(p[k].x, p[k].y);
            c.closePath();
            c.save(); c.clip();
            if (full) {
                // a hair over, so a source's own rounder corners stay inside ours
                var o = W * (j.scale || 1.04), s = Math.max(o / bw, o / bh);
                c.fillStyle = j.bg || "#000000"; c.fillRect(0, 0, W, W);
                c.drawImage(root.raster, (W - bw * s) / 2 - (x0 - (W - dw) / 2) * s, (W - bh * s) / 2 - (y0 - (W - dh) / 2) * s, dw * s, dh * s);
            } else {
                c.fillStyle = bg; c.fillRect(0, 0, W, W);
                var g = c.createLinearGradient(0, 0, 0, W);
                g.addColorStop(0, "rgba(255,255,255,0.10)"); g.addColorStop(1, "rgba(0,0,0,0.10)");
                c.fillStyle = g; c.fillRect(0, 0, W, W);
                var t = W * (j.scale || 0.68), s2 = t / Math.max(bw, bh);
                c.drawImage(root.raster, (W - bw * s2) / 2 - (x0 - (W - dw) / 2) * s2, (W - bh * s2) / 2 - (y0 - (W - dh) / 2) * s2, dw * s2, dh * s2);
            }
            c.restore();
            saveLater.restart();
        }
    }
    Timer { id: saveLater; interval: 20; onTriggered: { if (!cv.save(root.jobs[root.n].out)) console.log("app-icons: could not save " + root.jobs[root.n].out); root.next(); } }
}
