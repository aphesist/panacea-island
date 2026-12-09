pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

// panacea-island settings: date, time and weather - the clock and today's weather large, the choices under.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    readonly property var cfg: sys.cfg
    spacing: 22
    function set(k, v) { sys.cfg[k] = v; sys.saveCfg(); }
    property date now: new Date()
    Timer { interval: 1000; running: page.visible; repeat: true; triggeredOnStart: true; onTriggered: page.now = new Date() }
    property string tzNow: ""
    property bool ntp: true
    property var zones: []
    property string note: ""
    Component.onCompleted: { pStatus.running = true; pZones.running = true; }
    Process { id: pStatus; command: ["sh", "-c", "timedatectl show -p Timezone -p NTP --value | tr '\\n' '|'"]
              stdout: StdioCollector { onStreamFinished: { var a = text.trim().split("|"); page.tzNow = a[0] || ""; page.ntp = (a[1] || "").trim() === "yes"; } } }
    Process { id: pZones; command: ["timedatectl", "list-timezones"]
              stdout: StdioCollector { onStreamFinished: { var a = text.trim().split("\n").filter(x => x.length); if (a.length) page.zones = ["auto"].concat(a); } } }
    Process { id: pApply; property string args: ""; command: ["sh", "-c", args]
              onExited: code => { page.note = code === 0 ? "Done" : "That needs your password"; noteOff.restart(); pStatus.running = true; } }
    Timer { id: noteOff; interval: 4000; onTriggered: page.note = "" }
    function run(args, legacy) {
        pApply.args = !sys.rootHelperOk ? "pkexec " + legacy
            : "pkexec " + sys.rootHelper + " " + args.map(a => "'" + String(a).replace(/'/g, "") + "'").join(" ");
        pApply.running = true;
    }

    Column {
        Layout.fillWidth: true
        Layout.topMargin: 6; Layout.bottomMargin: 6
        spacing: 4
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: Qt.formatTime(page.now, page.cfg.clock12 ? (page.cfg.clockSeconds ? "h:mm:ss AP" : "h:mm AP") : (page.cfg.clockSeconds ? "hh:mm:ss" : "hh:mm"))
            color: page.t.fg
            font { family: page.cfg.fontDisplay || page.t.font; pixelSize: 58; weight: Font.Bold; features: ({ tnum: 1 }) }
        }
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: (page.cfg.clockWeekday ? Qt.formatDate(page.now, "dddd, ") : "") + Qt.formatDate(page.now, page.cfg.clockDateFmt || "d MMMM")
            color: page.t.soft
            font { family: page.t.font; pixelSize: page.t.tBody }
        }
    }

    PsGroup {
        sys: page.sys
        title: "Clock"
        PsSwitch { sys: page.sys; label: "24-hour time"; on: !page.cfg.clock12; onToggled: v => page.set("clock12", !v) }
        PsSwitch { sys: page.sys; label: "Seconds"; on: page.cfg.clockSeconds; onToggled: v => page.set("clockSeconds", v) }
        PsSwitch { sys: page.sys; label: "Day of the week"; on: page.cfg.clockWeekday; onToggled: v => page.set("clockWeekday", v) }
        SetPick { sys: page.sys; label: "Date"; value: page.cfg.clockDateFmt
                  options: ["d MMMM", "d MMM", "dd.MM.yyyy", "yyyy-MM-dd", "MMM d, yyyy"].map(f => ({ id: f, text: Qt.formatDate(page.now, f) }))
                  onPicked: id => page.set("clockDateFmt", id) }
        PsSwitch { sys: page.sys; label: "Set time automatically"; on: page.ntp
                   onToggled: v => page.run(["ntp", v ? "true" : "false"], "timedatectl set-ntp " + (v ? "true" : "false")) }
        RowLayout {
            Layout.fillWidth: true
            visible: !page.ntp
            spacing: 10
            PkField { id: stamp; sys: page.sys; Layout.fillWidth: true; placeholder: "yyyy-MM-dd hh:mm"
                      Component.onCompleted: text = Qt.formatDateTime(new Date(), "yyyy-MM-dd hh:mm") }
            SetButton { sys: page.sys; text: "Set"; onClicked: page.run(["settime", stamp.text], "timedatectl set-time '" + stamp.text.replace(/'/g, "") + "'") }
        }
        SetPick { sys: page.sys; label: "Time zone"; searchable: true; visibleRows: 7; value: page.cfg.clockTz
                  options: page.zones.map(z => ({ id: z, text: z === "auto" ? "Automatic · " + page.tzNow : z }))
                  onPicked: id => { page.set("clockTz", id); if (id !== "auto") page.run(["timezone", id], "timedatectl set-timezone " + id); } }
        Text { visible: page.note.length > 0; text: page.note; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
    }

    PsGroup {
        sys: page.sys
        title: "Weather"
        RowLayout {
            Layout.fillWidth: true
            spacing: 18
            PkIcon {
                id: sky
                sys: page.sys; size: 40; filled: true; color: page.t.fg
                name: /rain|drizzle/i.test(page.sys.weatherDesc || "") ? "drop" : /clear|sun/i.test(page.sys.weatherDesc || "") ? "sun" : "cloud"
                transform: Translate {
                    SequentialAnimation on y { loops: Animation.Infinite; running: page.visible && !page.sys.noMotion
                        NumberAnimation { to: -4; duration: 1600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 2; duration: 1600; easing.type: Easing.InOutSine } }
                }
            }
            Text { visible: page.sys.weatherReady; text: page.sys.weatherTemp + "°"; color: page.t.fg; font { family: page.t.font; pixelSize: 38; weight: Font.Bold } }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { Layout.fillWidth: true; elide: Text.ElideRight; color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tBody }
                       text: page.sys.weatherBusy ? "Checking…" : page.sys.weatherReady ? page.sys.weatherPlace
                             : ({ "no-key": "Add a key below", "no-city": "Add a city below", "bad-key": "That key didn't work", "no-such-city": "City not found",
                                  "network": "No connection" })[page.sys.weatherErr] || page.sys.weatherErr || "No weather yet" }
                Text { Layout.fillWidth: true; visible: page.sys.weatherReady; elide: Text.ElideRight; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
                       text: page.sys.weatherDesc + " · feels " + page.sys.weatherFeels + "° · " + page.sys.weatherHumidity + "% humid" }
            }
            SetButton { sys: page.sys; text: "Refresh"; enabled: !page.sys.weatherBusy; onClicked: page.sys.refreshWeather() }
        }
        PkField { sys: page.sys; Layout.fillWidth: true; placeholder: "City, e.g. Sao Paulo,BR"
                  Component.onCompleted: text = page.cfg.weatherCity
                  input.onEditingFinished: { page.set("weatherCity", text.trim()); page.sys.refreshWeather(); } }
        PkField { sys: page.sys; Layout.fillWidth: true; password: true; placeholder: "OpenWeatherMap key (free)"
                  Component.onCompleted: text = page.cfg.weatherKey
                  input.onEditingFinished: { page.set("weatherKey", text.trim()); page.sys.refreshWeather(); } }
        SetSelect { sys: page.sys; label: "Units"; value: page.cfg.weatherUnits
                    options: [{ id: "metric", text: "Celsius" }, { id: "imperial", text: "Fahrenheit" }]
                    onPicked: id => { page.set("weatherUnits", id); page.sys.refreshWeather(); } }
    }
}
