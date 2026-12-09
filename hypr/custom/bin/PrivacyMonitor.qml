import QtQuick
import Quickshell
import Quickshell.Io

// Event-driven PipeWire privacy state watcher (mic, camera, screen share).
Item {
    id: pm
    property var sys
    property bool mic: false
    property var micApps: []
    property bool cam: false
    property bool share: false
    property bool shareFull: false
    property bool alive: true

    visible: false
    width: 0; height: 0

    Process {
        id: proc
        command: ["python3", Quickshell.env("HOME") + "/.config/panacea/scripts/custom/privacy-watch.py"]
        running: pm.alive
        stdout: SplitParser {
            onRead: line => {
                var s = String(line || "").trim();
                if (!s) return;
                try {
                    var d = JSON.parse(s);
                    pm.mic = !!d.mic;
                    pm.micApps = Array.isArray(d.micApps) ? d.micApps : [];
                    pm.cam = !!d.cam;
                    pm.share = !!d.share;
                    pm.shareFull = !!d.shareFull;
                } catch (e) {}
            }
        }
        onExited: {
            pm.mic = false;
            pm.micApps = [];
            pm.cam = false;
            pm.share = false;
            pm.shareFull = false;
            if (pm.alive) restartTimer.restart();
        }
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: if (pm.alive && !proc.running) proc.running = true
    }

    Component.onDestruction: {
        pm.alive = false;
        restartTimer.stop();
        proc.running = false;
    }
}
