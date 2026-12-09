import QtQuick
import Quickshell
import Quickshell.Io

// Panacea kit - the island's own preferences that Panacea's settings.json has no key for (build 7).
// Panacea's cfg is a JsonAdapter with declared keys only: an unknown key can't be set and would be
// dropped on its next save. These live in ~/.config/hypr/custom/island-prefs.json (a folder that
// survives Panacea updates); every instance watches the file, so they stay in step.
//   PkPrefs { id: prefs }   prefs.adapter.widgetStyle   prefs.set("widgetStyle", "black")
FileView {
    id: pf
    path: Quickshell.env("HOME") + "/.config/hypr/custom/island-prefs.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    property bool ready: false      // the saved values have been read (or there is no file): animations may start
    onLoaded: ready = true
    onLoadFailed: ready = true
    adapter: JsonAdapter {
        property string widgetStyle: "glass"   // desktop widgets: "glass" (black .55 over the blurred wallpaper) | "black"
        property string filesView: "grid"      // Files: "grid" | "list" (Panacea's own filesMode is left alone)
        property string accentColor: "#6C63FF"      // the system accent (SYSTEM.md 10, round 3-4): Iris
        property string highlightColor: "#6C63FF"   // selected text
        property string colourLevel: "subtle"       // "monochrome" | "subtle" | "full"
        property bool aiOrbOnly: false              // Settings > AI: the Panacea orb stands in for every lab's own mark
    }
    function set(k, v) { pf.adapter[k] = v; pf.writeAdapter(); }
}
