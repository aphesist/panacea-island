// panacea-local motion v1
import QtQuick
import QtQuick.Layouts
import "PkNav.js" as Nav

// panacea-local (portal-patch v53): the collapsed island's status toasts (Bluetooth device,
// Wi-Fi network, charger) drawn with the kit: bare Phosphor icons (no glyph fonts, no icon
// in a circle), the kit's type roles, white for state and the one red only for trouble.
// Replaces Panacea's btCapsule / wifiCapsule / acCapsule (hidden by the patcher).
Item {
    id: tt
    property var sys
    readonly property var t: sys.pk
    readonly property bool blocked: sys.recPickActive || sys.voxActive
    // the island's width for each pill (SYSTEM.md 2.1, 3.3): the shell sizes the island from these
    readonly property real pillH: sys.pillH
    readonly property real labelX: t.pillPad(pillH, 22) + 22 + 8        // 38 (39 floating)
    readonly property real btWidth: btLine.natW
    readonly property real wifiWidth: wifiLine.natW
    readonly property real acWidth: 240
    property real rTL: 0   // the capsule's corners, for the charging light
    property real rTR: 0
    property real rBL: 0
    property real rBR: 0

    // build 7: navigation memory (PkNav.js) - this item is always loaded, so it is the one
    // place that sees every page change; the viewer uses it to go back where it came from
    Connections {
        target: tt.sys
        function onPageChanged() {
            Nav.prevPage = Nav.page;
            Nav.prevExpanded = tt.sys.expanded;
            Nav.page = tt.sys.page;
        }
    }
    Component.onCompleted: Nav.page = tt.sys.page

    // a level ring (battery, signal): track + white arc, red when low; the number inside
    // icon, a caption over a name, then (optional) something on the right
    // ---- Bluetooth device connected / disconnected / low battery
    PkToastLine {
        id: btLine
        sys: tt.sys
        visible: tt.sys.btToastActive && !tt.blocked
        trailOn: btRing.visible
        readonly property string kind: tt.sys.btToastType
        icon: tt.sys.btToastDisconnected ? "bluetooth-slash"
            : kind === "earbuds" ? "headphones" : kind === "mouse" ? "mouse"
            : kind === "keyboard" ? "keyboard" : kind === "gamepad" ? "game-controller"
            : kind === "phone" ? "device-mobile" : kind === "speaker" ? "speaker-high"
            : kind === "watch" ? "watch" : "bluetooth"
        iconFilled: !tt.sys.btToastDisconnected
        bad: tt.sys.btToastDisconnected || tt.sys.btToastLowBatt
        caption: tt.sys.btToastLowBatt ? "Low battery"
               : tt.sys.btToastDisconnected ? "Disconnected" : "Connected"
        name: tt.sys.btToastName
        PkRing {
            id: btRing
            sys: tt.sys
            visible: !tt.sys.btToastDisconnected && tt.sys.btConnectedBattery >= 0
            active: tt.sys.btToastActive
            level: Math.max(0, tt.sys.btConnectedBattery) / 100
            low: tt.sys.btConnectedBattery >= 0 && tt.sys.btConnectedBattery <= 20
        }
    }

    // ---- Wi-Fi network joined / lost
    PkToastLine {
        id: wifiLine
        sys: tt.sys
        visible: tt.sys.wifiToastActive && !tt.blocked
        readonly property int q: tt.sys.wifiToastQuality
        icon: tt.sys.wifiToastDisconnected ? "wifi-slash" : q > 66 ? "wifi-high" : q > 33 ? "wifi-medium" : "wifi-low"
        iconFilled: !tt.sys.wifiToastDisconnected
        bad: tt.sys.wifiToastDisconnected
        caption: tt.sys.wifiToastDisconnected ? "Disconnected" : q >= 0 && q <= 33 ? "Weak signal" : "Connected"
        name: tt.sys.wifiToastSsid
        // no ring: the level glyph shows the signal (SYSTEM.md 5)
    }

    // ---- charger plugged in / battery low (15 %): a liquid light fills the pill (ui/PkCharge.qml), the
    // bolt springs in and the percentage counts up with it.
    PkCharge {
        id: charge
        anchors.fill: parent
        on: tt.sys.acToastActive && !tt.blocked
        low: tt.sys.acToastKind === "lowbatt"
        level: tt.sys.batteryPct / 100
        still: !!tt.sys.noMotion
        rTL: tt.rTL; rTR: tt.rTR; rBL: tt.rBL; rBR: tt.rBR
        closed: tt.rTL > 0.5
        deepC: tt.t.chargeDeep; brightC: tt.t.chargeBright   // system accent (white in Monochrome)
    }
    Item {
        id: chargeRow
        readonly property bool low: tt.sys.acToastKind === "lowbatt"
        readonly property int pct: low ? tt.sys.batteryPct : Math.round(Math.min(charge.fill / charge.target, 1) * tt.sys.batteryPct)
        onVisibleChanged: if (visible && !tt.sys.noMotion) pop.restart()
        anchors.fill: parent
        visible: tt.sys.acToastActive && !tt.blocked && !tt.critShown
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: tt.t.dFast } }
        // lead: the 20 icon centred on the cap; label on x = 38; the % trailing at W - 16 (compact-pill grammar)
        PkIcon { id: bolt; sys: tt.sys; filled: true; size: tt.t.iMd
                 x: tt.t.pillPad(tt.pillH, size); anchors.verticalCenter: parent.verticalCenter
                 name: chargeRow.low ? "battery-warning" : "lightning"
                 color: chargeRow.low ? tt.t.accentText : tt.t.fg
                 NumberAnimation { id: pop; target: bolt; property: "scale"; from: 0.2; to: 1; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
        Text { x: tt.labelX; anchors.verticalCenter: parent.verticalCenter
               text: chargeRow.low ? "Low battery" : "Charging"
               color: chargeRow.low ? tt.t.accentText : tt.t.fg
               font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.Bold } }
        Text { x: parent.width - tt.t.s4 - implicitWidth; anchors.verticalCenter: parent.verticalCenter
               text: chargeRow.pct + "%"
               color: chargeRow.low ? tt.t.accentText : tt.t.fg
               font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.Bold; features: { "tnum": 1 } } }
    }

    // ---- critical battery (build 7): at 5 % on battery, once per discharge. It rides on the
    // shell's low-battery toast (red wave, its sound) and stays up (60 s at most) until Saver,
    // a click elsewhere on it, or the charger. "Saver" turns on the power saver like Home's
    // power mode (sys.setPowerProfile).
    readonly property int critAt: 5
    property bool critShown: false
    property bool critDone: false
    function critCheck() {
        var s = tt.sys;
        if (!s.isLaptop) return;
        if (s.acOnline || s.batteryCharging || s.batteryPct > tt.critAt + 3) {
            tt.critDone = false;
            if (tt.critShown) tt.critEnd();
            return;
        }
        if (s.batteryPct <= tt.critAt && !tt.critDone) {
            tt.critDone = true;
            tt.critShown = true;
            critTimer.restart();
            s.showAcToast("lowbatt");
        }
    }
    function critEnd() {
        tt.critShown = false;
        critTimer.stop();
        if (tt.sys.acToastShown && tt.sys.acToastKind === "lowbatt") tt.sys.dismissAcToast();
    }
    Timer { id: critTimer; interval: 60000; onTriggered: tt.critEnd() }
    Timer { interval: 5000; running: true; onTriggered: tt.critCheck() }   // already at 5 % when the shell starts
    Connections {
        target: tt.sys
        function onBatteryPctChanged() { tt.critCheck(); }
        function onAcOnlineChanged() { tt.critCheck(); }
        function onBatteryChargingChanged() { tt.critCheck(); }
        // the shell's toast timer (3.5 s) lets go; the critical one stays
        function onAcToastShownChanged() { if (!tt.sys.acToastShown && tt.critShown) tt.sys.acToastShown = true; }
    }
    Item {
        id: crit
        anchors.fill: parent
        visible: tt.critShown && tt.sys.acToastActive && !tt.blocked
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: tt.t.dFast } }
        MouseArea { anchors.fill: parent; onClicked: tt.critEnd() }   // a click on the toast dismisses it
        PkIcon {
            id: critIcon
            sys: tt.sys; filled: true; size: tt.t.iMd; name: "battery-warning"; color: tt.t.accentText
            x: tt.t.pillPad(crit.height, size); anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            x: tt.labelX; anchors.verticalCenter: parent.verticalCenter
            text: "Battery " + tt.sys.batteryPct + "%"
            color: tt.t.accentText   // same grammar as the 15 % low-battery pill (SYSTEM.md 4)
            font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.Bold }
        }
        // the one white action; its round end runs with the pill's (pillPad mirrored for a pill)
        Rectangle {
            id: saver
            anchors.right: parent.right; anchors.rightMargin: (crit.height - height) / 2
            anchors.verticalCenter: parent.verticalCenter
            height: crit.height - 12; width: saverText.implicitWidth + 2 * tt.t.s3; radius: height / 2
            color: saverMa.containsMouse ? Qt.darker(tt.t.on, 1.05) : tt.t.on
            Behavior on color { ColorAnimation { duration: tt.t.dFast } }
            scale: saverMa.pressed ? 0.97 : 1
            Behavior on scale { NumberAnimation { duration: tt.t.dFast } }
            Text { id: saverText; anchors.centerIn: parent; text: "Saver"; color: tt.t.onInk
                   font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.DemiBold } }
            MouseArea { id: saverMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { tt.sys.setPowerProfile("power-saver"); tt.critEnd(); } }
        }
    }

    // ---- volume / microphone / brightness / night light (build 7, round 2 OSD: A's Fluent icons
    // on today's weight: 150 x 6 line, 14 px bold value; brightness white; muted = the slashed
    // icon, a faded fill). Off until the shell hides its own osdCapsule / nightCapsule and sets
    // osdHooked (a shell.qml change, owned by portal-patch.py); same size as osdCapsule.
    property bool osdHooked: false
    readonly property bool osdOn: osdHooked && tt.sys.osdActive && !tt.blocked && !tt.sys.toastActive
                                  && !tt.sys.btToastActive && !tt.sys.wifiToastActive && !tt.sys.acToastActive
    // SYSTEM.md 3.3: the OSD pill is labelX + 150 + 12 + 40 + 16 wide (256 notch, 258 floating), everything on the axis grid
    readonly property real osdWidth: Math.round((labelX + 150 + 12 + 40 + 16) / 2) * 2
    Item {
        id: osdRow
        anchors.fill: parent
        visible: tt.osdOn && tt.sys.osdKind !== "night"
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: tt.t.dFast } }
        readonly property string k: tt.sys.osdKind
        PkIcon {
            // one family (Fluent Regular, the pill's 20 px), the glyph follows the level:
            // speaker 0 / 1 / 2 waves, a small-rayed sun up to half, the full sun above
            sys: tt.sys; x: tt.t.pillPad(tt.pillH, size); anchors.verticalCenter: parent.verticalCenter
            size: tt.t.iMd; filled: true   // owner: status icons with no selected state are filled
            readonly property real v: tt.sys.osdValue
            color: tt.sys.osdMuted ? tt.t.muted : tt.t.fg
            name: osdRow.k === "mic" ? (tt.sys.osdMuted ? "microphone-slash" : "microphone")
                : osdRow.k === "bright" ? (v > 0.5 ? "sun-full" : "sun-low")
                : tt.sys.osdMuted ? "speaker-x" : v < 0.01 ? "speaker-none" : v <= 0.5 ? "speaker-low" : "speaker-high"
        }
        Rectangle {   // the 150 x 6 track, starting on the label column (x = 38)
            x: tt.labelX; width: 150; height: 6; anchors.verticalCenter: parent.verticalCenter
            radius: 3; color: tt.t.track
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, tt.sys.osdValue)); height: parent.height; radius: 3
                color: tt.sys.osdMuted ? tt.t.faint : tt.t.accentFullOn
                Behavior on width { NumberAnimation { duration: tt.t.dFast; easing.type: Easing.BezierSpline; easing.bezierCurve: PkMotion.curve } }
                Behavior on color { ColorAnimation { duration: tt.t.dFast } }
            }
        }
        Text {   // the value is the state: 12 Bold, a 40 wide box, right edge at W - 16
            x: parent.width - tt.t.s4 - 40; width: 40; anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: tt.sys.osdMuted ? "—" : Math.round(tt.sys.osdValue * 100) + "%"
            color: tt.t.fg
            font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.Bold; features: { "tnum": 1 } }
        }
    }
    Item {
        id: nightRow
        anchors.fill: parent
        visible: tt.osdOn && tt.sys.osdKind === "night"
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: tt.t.dFast } }
        PkIcon { sys: tt.sys; x: tt.t.pillPad(tt.pillH, size); anchors.verticalCenter: parent.verticalCenter
                 size: tt.t.iMd; filled: true; name: "moon"; color: tt.t.fg }
        Text {
            x: tt.labelX; anchors.verticalCenter: parent.verticalCenter
            text: tt.sys.osdValue > 0.5 ? "Night light on" : "Night light off"
            color: tt.t.fg
            font { family: tt.t.font; pixelSize: tt.t.tLabel; weight: Font.Bold }
        }
    }
}
