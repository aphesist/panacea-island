import QtQuick
import QtQuick.Effects
import Quickshell

// written by portal-patch.py (panacea-island) - an @tag's icon in the Zen bar (v96): the site's real
// icon in colour (fetched by scripts/custom/zen-tag-icons.py into ~/.local/share/panacea-island/
// zen-tag-icons/<tag>.png), corners rounded; a light plate behind black-on-clear logos (index.json
// "dark"). tag.icon overrides it: an image path, or a Phosphor icon name. Else the site's icon from
// Zen's own cache, else its letter.
Item {
    id: ti
    property var sys
    property var tag: null
    property int size: 16
    property var index: ({})          // zen-tag-icons/index.json
    property string dir: ""           // zen-tag-icons/
    property int stamp: 0             // bumped when the icons are fetched again
    property color tint: sys ? sys.colFg : "white"
    width: size; height: size
    readonly property string ov: tag && tag.icon ? String(tag.icon) : ""
    readonly property bool glyph: ov !== "" && ov.indexOf("/") < 0
    function hostOf(u) { var m = String(u || "").match(/^https?:\/\/([^\/:?#]+)/); return m ? m[1] : ""; }
    readonly property string key: tag ? String(tag.tag).toLowerCase() : ""
    readonly property string src: {
        if (!tag || glyph) return "";
        if (ov) return (ov.charAt(0) === "~" ? (Quickshell.env("HOME") + ov.slice(1)) : ov).replace(/^(?!file:)/, "file://");
        if (dir && index && index[key]) return "file://" + dir + "/" + key + ".png?" + stamp;
        var h = hostOf(tag.home || tag.url), ic = (sys && sys.zenIcons) || {};
        var f = ic[h] || ic[h.replace(/^www\./, "")] || ic["www." + h];
        return f ? "file://" + f : "";
    }
    readonly property bool ready: img.status === Image.Ready
    PkSquircle {   // the plate for dark logos
        anchors.fill: parent
        visible: ti.ready && !!(ti.index && ti.index[ti.key] && ti.index[ti.key].dark)
        radius: ti.size * 0.2237   // the app-icon corner (PkAppIcon.frag)
        color: "#e8e8e8"
    }
    Image {
        id: img
        anchors.fill: parent
        source: ti.src
        sourceSize: Qt.size(64, 64)
        fillMode: Image.PreserveAspectFit
        smooth: true; mipmap: true
        asynchronous: true
        visible: false
        layer.enabled: true
    }
    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        PkSquircle { anchors.fill: parent; radius: ti.size * 0.2237; color: "#ffffff" }
    }
    MultiEffect {
        anchors.fill: parent
        visible: ti.ready
        source: img
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    PkIcon { anchors.centerIn: parent; visible: ti.glyph; sys: ti.sys; name: ti.glyph ? ti.ov : ""; size: ti.size; filled: true; color: ti.tint }
    Text {
        anchors.centerIn: parent
        visible: !ti.glyph && !ti.ready
        text: ti.tag ? String(ti.tag.name || ti.tag.tag).charAt(0).toUpperCase() : ""
        color: ti.tint
        font { family: ti.sys ? ti.sys.fontFam : "monospace"; pixelSize: Math.round(ti.size * 0.85); bold: true }
    }
}
