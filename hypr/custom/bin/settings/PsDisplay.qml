pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// panacea-island settings: Displays (redo). The connected displays drawn to scale on a stage (wallpaper,
// name, resolution); drag one to rearrange (it snaps to the edge of another), click to select. Under it the
// selected display's settings, then brightness and night light. Backing calls are the old page's:
// sys.monApply / brightSet / applyVibrance / setNightLight / setNightTemp / setNightAuto / setNightTimes, cfg.pillScreen.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    Layout.fillWidth: true
    spacing: 22

    // [{ name, desc, w, h, rr, scale, transform, vrr, x, y, modes, disabled, mirror, lw, lh }]  (lw, lh: logical size)
    property var mons: []
    property string sel: ""
    readonly property var cur: mons.find(m => m.name === page.sel) || (mons.length ? mons[0] : null)
    property string dragName: ""           // the display being dragged and where the pointer holds it (logical px)
    property real dragX: 0
    property real dragY: 0

    component Title: Text {
        Layout.fillWidth: true
        color: page.t.fg; elide: Text.ElideRight
        font { family: page.t.font; pixelSize: page.t.tBody; weight: Font.DemiBold }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }

    // ------------------------------------------------------------------ data
    function load(raw) {
        page.mons = raw.map(m => {
            var swap = m.transform % 2 === 1, sc = m.scale > 0 ? m.scale : 1;
            return { name: m.name, desc: m.description || "", w: m.width, h: m.height, rr: m.refreshRate, scale: m.scale, transform: m.transform,
                     vrr: !!m.vrr, x: m.x, y: m.y, modes: m.availableModes || [], disabled: !!m.disabled,
                     mirror: m.mirrorOf && m.mirrorOf !== "none" ? m.mirrorOf : "",
                     lw: (swap ? m.height : m.width) / sc, lh: (swap ? m.width : m.height) / sc };
        });
        if (!page.mons.some(m => m.name === page.sel)) page.sel = page.mons.length ? page.mons[0].name : "";
    }
    Component.onCompleted: {
        page.sys.brightRefresh(false);
        pMons.running = true;
    }
    Process {
        id: pMons
        command: ["sh", "-c", "hyprctl -j monitors all"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.load(JSON.parse(text.slice(text.lastIndexOf("[{")))); } catch (e) { page.mons = []; } }
        }
    }
    Timer { id: reload; interval: 700; onTriggered: { pMons.running = false; pMons.running = true; } }

    // applied through the shell (it also remembers the setting across a reload), one display at once
    function apply(m, over) {
        page.sys.monApply(m.name, {
            w: over.w !== undefined ? over.w : m.w, h: over.h !== undefined ? over.h : m.h,
            rr: over.rr !== undefined ? over.rr : m.rr, scale: over.scale !== undefined ? over.scale : m.scale,
            transform: over.transform !== undefined ? over.transform : m.transform, vrr: m.vrr,
            mirror: over.mirror !== undefined ? over.mirror : m.mirror, disabled: over.disabled !== undefined ? over.disabled : m.disabled,
            pos: over.pos !== undefined ? over.pos : Math.round(m.x) + "x" + Math.round(m.y)
        });
        reload.restart();
    }
    function resList(m) {
        var seen = {}, out = [];
        (m.modes || []).forEach(s => { var r = s.split("@")[0]; if (!seen[r]) { seen[r] = true; out.push({ id: r, text: r.replace("x", " × ") }); } });
        if (!out.length) out.push({ id: m.w + "x" + m.h, text: m.w + " × " + m.h });
        return out;
    }
    function rrList(m, res) {
        var out = [];
        (m.modes || []).forEach(s => { var p = s.split("@"); if (p[0] !== res) return; var hz = parseFloat(p[1]); if (out.indexOf(hz) < 0) out.push(hz); });
        if (!out.length) out.push(m.rr);
        return out.sort((a, b) => b - a);
    }
    function brightOf(name) {
        var l = page.sys.brightList || [];
        for (var i = 0; i < l.length; i++) if (l[i].name === name) return l[i];
        if (l.length === 1 && page.sys.brightBackend === "backlight") return l[0];
        return null;
    }
    function others(name) { return page.mons.filter(m => m.name !== name && !m.disabled); }
    // where a dragged display lands: flush against the nearest edge of another one, aligned to its edges when close
    function snap(m, x, y) {
        var best = null, bd = 1e18, thr = 140;
        function along(v, size, ov, osize) {
            if (Math.abs(v - ov) < thr) return ov;
            if (Math.abs(v + size - (ov + osize)) < thr) return ov + osize - size;
            return Math.max(ov - size + 240, Math.min(ov + osize - 240, v));
        }
        page.others(m.name).forEach(o => {
            [{ x: o.x + o.lw, y: along(y, m.lh, o.y, o.lh) }, { x: o.x - m.lw, y: along(y, m.lh, o.y, o.lh) },
             { x: along(x, m.lw, o.x, o.lw), y: o.y + o.lh }, { x: along(x, m.lw, o.x, o.lw), y: o.y - m.lh }].forEach(c => {
                var d = (c.x - x) * (c.x - x) + (c.y - y) * (c.y - y);
                if (d < bd) { bd = d; best = c; }
            });
        });
        return best || { x: m.x, y: m.y };
    }
    // Mirror and Enabled go through the same monApply as the rest (the shell remembers them and re-applies them after a reload
    // or a restart). Two calls in a row would cut each other off, so a follow-up waits for the first.
    Timer { id: later; interval: 700; property var fn: null; onTriggered: { if (fn) fn(); fn = null; } }
    function unmirrorOthers(m) {   // nobody may keep mirroring a display that is going away or itself mirroring
        var l = page.mons.filter(x => x.mirror === m.name);
        l.forEach(x => page.apply(x, { mirror: "" }));
        return l.length > 0;
    }
    function setMirror(m, on) {
        if (!on) { page.apply(m, { mirror: "" }); return; }
        var o = page.others(m.name).find(x => !x.mirror || x.mirror === m.name);
        if (!o) return;
        if (page.unmirrorOthers(m)) { later.fn = () => page.apply(m, { mirror: o.name }); later.restart(); }
        else page.apply(m, { mirror: o.name });
    }
    // the last lit display stays on (the shell guards it too)
    function canDisable(m) { return !m.disabled && page.others(m.name).length > 0; }
    function setEnabled(m, on) {
        if (!on && !page.canDisable(m)) return;
        if (!on && page.unmirrorOthers(m)) { later.fn = () => page.apply(m, { disabled: true }); later.restart(); }
        else page.apply(m, { disabled: !on });
    }
    function commitNight() {
        page.sys.setNightTimes(startField.text, endField.text);
        startField.text = page.cfg.nightStart; endField.text = page.cfg.nightEnd;
    }

    // ------------------------------------------------------------------ arrangement
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; Layout.leftMargin: 16; text: "Arrangement"; color: page.t.muted
                   font { family: page.t.font; pixelSize: page.t.tLabel; weight: Font.DemiBold } }
            PkTextButton { sys: page.sys; text: "Detect displays"; icon: "arrows-clockwise"
                           onClicked: { pMons.running = false; pMons.running = true; } }
        }
        PkSquircle {
            id: stage
            Layout.fillWidth: true; implicitHeight: 280
            radius: page.t.rSurface; outlined: true; strokeColor: page.t.stroke
            // to scale: one factor for all, with room around them to drag into
            readonly property real pad: 24
            readonly property var box: {
                var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9, mw = 0, mh = 0;
                page.mons.forEach(m => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + m.lw); y1 = Math.max(y1, m.y + m.lh);
                                         mw = Math.max(mw, m.lw); mh = Math.max(mh, m.lh); });
                return page.mons.length ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0, mw: mw, mh: mh } : { x: 0, y: 0, w: 1920, h: 1080, mw: 1920, mh: 1080 };
            }
            readonly property real room: page.mons.length > 1 ? 1 : 0.2      // alone, nothing to drag into
            readonly property real f: Math.min((width - 2 * pad) / (box.w + 0.4 * room * box.mw), (height - 2 * pad) / (box.h + 0.5 * room * box.mh))
            readonly property real ox: (width - box.w * f) / 2 - box.x * f
            readonly property real oy: (height - box.h * f) / 2 - box.y * f
            Item {
                anchors.fill: parent; clip: true
                // the landing spot while one is being dragged
                PkSquircle {
                    readonly property var m: page.mons.find(d => d.name === page.dragName) || null
                    readonly property var s: m ? page.snap(m, page.dragX, page.dragY) : null
                    visible: !!m
                    x: s ? stage.ox + s.x * stage.f : 0; y: s ? stage.oy + s.y * stage.f : 0
                    width: m ? m.lw * stage.f : 0; height: m ? m.lh * stage.f : 0
                    radius: page.t.rControl; outlined: true; strokeColor: page.t.fg; strokeWidth: 1.5
                    color: page.t.selected
                }
                Repeater {
                    model: page.mons
                    delegate: Item {
                        id: tile
                        required property var modelData
                        readonly property bool chosen: modelData.name === page.cur.name
                        readonly property bool dragging: page.dragName === modelData.name
                        property real grabX: 0
                        property real grabY: 0
                        x: stage.ox + (dragging ? page.dragX : modelData.x) * stage.f
                        y: stage.oy + (dragging ? page.dragY : modelData.y) * stage.f
                        width: modelData.lw * stage.f; height: modelData.lh * stage.f
                        z: dragging ? 5 : chosen ? 2 : 1
                        opacity: modelData.disabled ? 0.3 : chosen || dragging ? 1 : ma.containsMouse ? 0.85 : 0.6
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on x { enabled: !tile.dragging; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: !tile.dragging; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        scale: dragging ? 1.02 : 1
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                        PsScreen {   // wallpaper inside the hairline, concentric (as PsChoice)
                            sys: page.sys; anchors.fill: parent; anchors.margins: 3; round: page.t.rControl - 3; dim: 0.4
                            Column {
                                x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; spacing: 1
                                Text { text: tile.modelData.name + (page.cfg.pillScreen === tile.modelData.name ? "  ·  Primary" : tile.modelData.mirror ? "  ·  Mirror" : "")
                                       color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tLabel; weight: Font.DemiBold } }
                                Text { text: tile.modelData.w + " × " + tile.modelData.h + "  ·  " + Math.round(tile.modelData.rr) + " Hz"
                                       color: page.t.soft; font { family: page.t.font; pixelSize: page.t.tCaption } }
                            }
                        }
                        PkSquircle {
                            anchors.fill: parent; radius: page.t.rControl
                            outlined: true; strokeWidth: tile.chosen ? 2 : 1; strokeColor: tile.chosen ? page.t.fg : page.t.stroke
                            Behavior on strokeColor { ColorAnimation { duration: 200 } }
                        }
                        MouseArea {
                            id: ma; anchors.fill: parent; hoverEnabled: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                            onPressed: m => { page.sel = tile.modelData.name; tile.grabX = m.x; tile.grabY = m.y; }
                            onPositionChanged: m => {
                                if (!pressed) return;
                                var p = ma.mapToItem(stage, m.x, m.y);
                                if (page.dragName === "" && Math.abs(m.x - tile.grabX) + Math.abs(m.y - tile.grabY) < 6) return;
                                page.dragName = tile.modelData.name;
                                page.dragX = (p.x - tile.grabX - stage.ox) / stage.f;
                                page.dragY = (p.y - tile.grabY - stage.oy) / stage.f;
                            }
                            onReleased: {
                                if (page.dragName !== tile.modelData.name) return;
                                var s = page.snap(tile.modelData, page.dragX, page.dragY);
                                page.dragName = "";
                                if (Math.round(s.x) !== Math.round(tile.modelData.x) || Math.round(s.y) !== Math.round(tile.modelData.y))
                                    page.apply(tile.modelData, { pos: Math.round(s.x) + "x" + Math.round(s.y) });
                            }
                        }
                    }
                }
            }
            Text {
                visible: page.mons.length === 0; anchors.centerIn: parent
                text: "No displays found: hyprctl did not answer."; color: page.t.muted
                font { family: page.t.font; pixelSize: page.t.tLabel }
            }
        }
        Note { Layout.leftMargin: 16; visible: page.mons.length > 1; text: "Drag a display to rearrange, click to select." }
    }

    // ------------------------------------------------------------------ the selected display
    PsGroup {
        id: grp
        sys: page.sys
        visible: !!page.cur
        title: page.cur ? page.cur.name + (page.cur.desc ? "  ·  " + page.cur.desc : "") : ""
        readonly property string res: page.cur ? page.cur.w + "x" + page.cur.h : ""
        SetSelect {
            sys: page.sys; label: "Resolution"
            options: page.cur ? page.resList(page.cur) : []; value: grp.res
            onPicked: id => { var wh = id.split("x"); page.apply(page.cur, { w: +wh[0], h: +wh[1], rr: page.rrList(page.cur, id)[0] }); }
        }
        SetSelect {
            sys: page.sys; label: "Refresh rate"
            options: page.cur ? page.rrList(page.cur, grp.res).map(hz => ({ id: String(hz), text: hz.toFixed(2) + " Hz" })) : []
            value: page.cur ? String(page.rrList(page.cur, grp.res).find(hz => Math.abs(hz - page.cur.rr) < 0.6) || page.cur.rr) : ""
            onPicked: id => page.apply(page.cur, { rr: parseFloat(id) })
        }
        Text {   // an empty mode list means the EDID was not read: no graphics driver
            Layout.fillWidth: true; visible: page.cur && (page.cur.modes || []).length === 0; wrapMode: Text.WordWrap
            text: "This display did not report its modes. That usually means the graphics driver is not installed."
            color: page.t.accentText; font { family: page.t.font; pixelSize: page.t.tCaption }
        }
        SetSlider {
            sys: page.sys; label: "Scale"; from: 1; to: 3; step: 0.05; decimals: 2; suffix: "×"
            value: page.cur ? page.cur.scale : 1
            onMoved: v => page.apply(page.cur, { scale: v })
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 10
            Title { text: "Rotation" }
            PsChoice {
                sys: page.sys
                value: page.cur ? String(page.cur.transform) : "0"
                options: [{ id: "0", text: "0°" }, { id: "1", text: "90°" }, { id: "2", text: "180°" }, { id: "3", text: "270°" }]
                previewH: 64
                preview: Component {
                    Item {
                        id: rp
                        property var option: ({ id: "0" })
                        property bool chosen: false
                        PkSquircle {   // a display with its top edge marked: it turns the way the screen will
                            anchors.centerIn: parent; width: 52; height: 32; radius: 6
                            rotation: Number(rp.option.id) * -90
                            outlined: true; strokeWidth: 1.5; strokeColor: page.t.soft
                            Rectangle { x: 6; y: 5; width: 14; height: 3; radius: 1.5; color: page.t.soft }
                        }
                    }
                }
                onPicked: id => page.apply(page.cur, { transform: +id })
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 10
            visible: !!page.cur && !page.cur.disabled && page.others(page.cur.name).length > 0
            Title { text: "Use with other displays" }
            PsChoice {
                sys: page.sys
                value: page.cur && page.cur.mirror ? "mirror" : "extend"
                options: [{ id: "extend", text: "Extend" }, { id: "mirror", text: "Mirror" }]
                previewH: 64
                preview: Component {
                    Item {
                        id: mp
                        property var option: ({ id: "extend" })
                        property bool chosen: false
                        readonly property bool mir: option.id === "mirror"
                        PkSquircle { x: parent.width / 2 - (mp.mir ? 26 : 50); y: parent.height / 2 - 16; width: 50; height: 32; radius: 6
                                     outlined: true; strokeWidth: 1.5; strokeColor: page.t.soft }
                        PkSquircle { x: parent.width / 2 - (mp.mir ? 26 : -1); y: parent.height / 2 - 16; width: 50; height: 32; radius: 6
                                     outlined: true; strokeWidth: 1.5; strokeColor: page.t.soft; color: mp.mir ? "#00000000" : "#00000000" }
                    }
                }
                onPicked: id => page.setMirror(page.cur, id === "mirror")
            }
        }
        PsSwitch {
            sys: page.sys; visible: page.mons.length > 1; label: "Primary display"
            enabled: !!page.cur && !page.cur.disabled
            on: !!page.cur && page.cfg.pillScreen === page.cur.name
            onToggled: v => { page.cfg.pillScreen = v ? page.cur.name : "auto"; page.sys.saveCfg(); }
        }
        Note { visible: page.mons.length > 1; text: "The island lives on the primary display."; Layout.topMargin: -12 }
        PsSwitch {
            sys: page.sys; visible: page.mons.length > 1; label: "Island follows the active screen"
            enabled: page.cfg.pillScreen !== "auto"          // with no primary there is nowhere to stay: it follows
            on: !!page.cfg.pillFollow || page.cfg.pillScreen === "auto"
            onToggled: v => { page.cfg.pillFollow = v; page.sys.saveCfg(); }
        }
        Note { visible: page.mons.length > 1; Layout.topMargin: -12
               text: page.cfg.pillScreen === "auto" ? "Choose a primary display to let the island stay on it."
                     : "On: the island jumps to the screen you are working on. Off: it stays on the primary display." }
        PsSwitch {
            sys: page.sys; visible: page.mons.length > 1; label: "Enabled"
            enabled: !!page.cur && (page.cur.disabled || page.canDisable(page.cur))
            on: !!page.cur && !page.cur.disabled
            onToggled: v => page.setEnabled(page.cur, v)
        }
        Note { visible: page.mons.length > 1 && !!page.cur && !page.cur.disabled && !page.canDisable(page.cur); Layout.topMargin: -12
               text: "This is the only display that is on, so it stays on." }
    }

    // ------------------------------------------------------------------ night light
    PsGroup {
        sys: page.sys
        title: "Night light"
        PsSwitch { sys: page.sys; label: "Night light"; on: page.cfg.nightLight; onToggled: v => page.sys.setNightLight(v, true) }
        SetSlider {
            sys: page.sys; label: "Warmth"; from: 2500; to: 6500; step: 100; suffix: "K"
            value: page.cfg.nightTemp; onMoved: v => page.sys.setNightTemp(v)
        }
        PsSwitch { sys: page.sys; label: "Turn on by schedule"; on: page.cfg.nightAuto; onToggled: v => page.sys.setNightAuto(v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 12; visible: page.cfg.nightAuto
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 100; spacing: 6
                Note { text: "From" }
                PkField { id: startField; sys: page.sys; tinted: true; Layout.fillWidth: true; text: page.cfg.nightStart
                          input.onEditingFinished: page.commitNight() }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 100; spacing: 6
                Note { text: "To" }
                PkField { id: endField; sys: page.sys; tinted: true; Layout.fillWidth: true; text: page.cfg.nightEnd
                          input.onEditingFinished: page.commitNight() }
            }
        }
        Text {
            Layout.fillWidth: true; visible: !page.sys.nightAvailable; wrapMode: Text.WordWrap
            text: "Night light needs wlsunset (niri) or hyprsunset (Hyprland). Install one and this starts working."
            color: page.t.accentText; font { family: page.t.font; pixelSize: page.t.tCaption }
        }
    }

    // ------------------------------------------------------------------ brightness
    PsGroup {
        id: bright
        sys: page.sys
        title: "Brightness"
        readonly property var b: page.cur ? page.brightOf(page.cur.name) : null
        SetSlider {
            sys: page.sys; visible: bright.b !== null; label: page.cur ? page.cur.name : "Display"; from: 1; to: 100; step: 1; suffix: "%"
            value: bright.b ? bright.b.pct : 0
            onMoved: v => { if (bright.b) page.sys.brightSet(bright.b.id, v); }
        }
        Text {   // never hide a setting silently
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            visible: bright.b === null && !page.sys.batteryPresent
            text: !page.sys.ddcutilPresent ? "An external display's brightness is set through ddcutil, which is not installed. Install the ddcutil package and the slider appears here."
                  : "This display does not answer brightness requests over DDC/CI. Usually there is a DDC/CI switch in its own menu."
            color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
        }
        SetSlider {   // one setting for the whole picture (the compositor applies it), as before
            sys: page.sys; label: "Colour intensity"; from: 0; to: 100; step: 5; suffix: "%"
            value: page.cfg.vibrance; onMoved: v => page.sys.applyVibrance(v)
        }
    }
}
