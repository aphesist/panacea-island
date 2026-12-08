import QtQuick
import Quickshell
import Quickshell.Io
import "BotOrbGrok.js" as Gk

// Loads the Grok engine's clip data (data/grok-clips.json in the repo, put there by install.sh) once for the whole shell:
// ~/.local/share/panacea-private/grok-clips.json. Missing or unreadable: nothing happens (ready stays false and every
// BotOrb keeps `grammar` off). BotOrb instantiates this only while grammar is wanted and the data is not loaded.
Item {
    id: gd
    visible: false
    signal ready()
    property string path: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/panacea-private/grok-clips.json"
    Component { id: reader; FileView { blockLoading: true; printErrors: false } }
    Component.onCompleted: {
        if (Gk.ready()) { ready(); return; }
        var fv = reader.createObject(gd, { path: gd.path });
        var ok = false;
        try { var t = fv.text(); if (t) ok = Gk.setData(JSON.parse(t)); } catch (e) { ok = false; }
        fv.destroy();
        if (ok) ready();
    }
}
