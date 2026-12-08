import QtQuick

// app-icons.py's painter: one 512 px glass tile per job (ui/shaders/PkAppIcon.frag), on the GPU,
// offscreen.  qml6 app-icons.qml -- jobs.json
Item {
    id: root
    width: 512; height: 512
    property var jobs: []
    property int n: -1
    property var job: ({ x: 0, y: 0, w: 512, h: 512, top: "#000000", bottom: "#000000", full: false, src: "" })
    function next() {
        n += 1;
        if (n >= jobs.length) { Qt.quit(); return; }
        job = jobs[n];
        img.source = "file://" + job.src;
        if (img.status === Image.Error) { console.log("app-icons: cannot read " + job.src); next(); return; }
        settle.restart();
    }
    Component.onCompleted: {
        var x = new XMLHttpRequest();
        x.open("GET", "file://" + Qt.application.arguments[Qt.application.arguments.length - 1], false);
        x.send();
        jobs = JSON.parse(x.responseText);
        next();
    }
    Item {
        id: art
        width: 512; height: 512
        Image { id: img; x: root.job.x; y: root.job.y; width: root.job.w; height: root.job.h
                asynchronous: false; cache: false; smooth: true; mipmap: true }
    }
    ShaderEffectSource { id: tex; sourceItem: art; hideSource: true; textureSize: Qt.size(1024, 1024); mipmap: true; smooth: true }
    ShaderEffect {
        id: tile
        width: 512; height: 512
        property var art: tex
        property color topC: root.job.top
        property color bottomC: root.job.bottom
        property real full: root.job.full ? 1 : 0
        fragmentShader: Qt.resolvedUrl("../ui/shaders/PkAppIcon.frag.qsb")
    }
    Timer { id: settle; interval: 80; onTriggered: tile.grabToImage(function (r) {
        if (!r.saveToFile(root.job.out)) console.log("app-icons: could not save " + root.job.out);
        root.next();
    }, Qt.size(512, 512)) }
}
