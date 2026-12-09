pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// panacea-island settings: System (repass). A hero on top: a foot terminal that has just run fastfetch (it replaces
// the old "Machine" list: system, kernel, compositor, CPU, GPU, host name, uptime, shell all live in it), then the page's own
// functions in the island grammar: Language, Updates (check / update / progress), Right now (live meters),
// Default browser, Battery charge limit, Reset (two taps). Backing calls are the old page's: sys.setLang,
// sys.checkUpdate / applyUpdate, sys.resetCfg, scriptDir/browser.sh, hypr/custom/bin/charge-limit, the same
// 2 s probe (pLive) as SetSystem.qml, and a one-shot read-only probe (pInfo) for the fetch hero, run when the
// page opens. `fx` (design harness only) stands in for them.
ColumnLayout {
    id: page
    property var sys
    readonly property var t: sys.pk
    Layout.fillWidth: true
    spacing: 22
    readonly property var fx: (sys.fixture && sys.fixture.system) ? sys.fixture.system : ({})
    property bool armed: !!fx.armed
    Timer { id: disarm; interval: 4000; onTriggered: page.armed = false }

    // ---- machine (pInfo, once) and live (pLive, every 2 s) values
    property var info: fx.infoText ? parseInfo(fx.infoText) : (fx.info || ({}))
    property var live: fx.live || ({ mem: [0, 1], swap: [0, 0], disk: [0, 1], cpuT: -1, gpuT: -1, load: 0, procs: 0, selfMb: 0 })
    property var locales: [{ id: "en", text: "English" }]
    property var browsers: fx.browsers || []
    property string browserCur: fx.browserCur || ""
    property string chargeFile: fx.chargeFile || ""
    property string chargeLimit: fx.chargeLimit || ""

    function parseInfo(text) {
        var o = { gpus: [] };
        for (var l of String(text).split("\n")) {
            var i = l.indexOf("=");
            if (i < 1) continue;
            var k = l.substring(0, i), v = l.substring(i + 1).trim();
            if (k === "gpu") {
                var b = v.match(/\[([^\]]+)\]\s*$/), vendor = v.split(" ")[0];
                o.gpus.push(b ? ((vendor === "Intel" || vendor === "NVIDIA") ? vendor + " " : "") + b[1] : v.replace(/ Corporation/, ""));
            } else o[k] = v;
        }
        return o;
    }
    Process {
        id: pInfo
        running: !page.fx.info && !page.fx.infoText
        command: ["sh", "-c", ". /etc/os-release 2>/dev/null; " +
            "echo \"user=$(id -un)\"; echo \"host=$(cat /etc/hostname 2>/dev/null || uname -n)\"; " +
            "echo \"os=${PRETTY_NAME:-Linux} $(uname -m)\"; " +
            "echo \"model=$(cat /sys/class/dmi/id/product_name 2>/dev/null) $(cat /sys/class/dmi/id/product_version 2>/dev/null)\"; " +
            "echo \"kernel=$(uname -r)\"; " +
            "echo \"uptime=$(uptime -p | sed -e 's/^up //' -e 's/ minutes\\{0,1\\}/ mins/' -e 's/ hours\\{0,1\\}/ hours/')\"; " +
            "echo \"pkgs=$(pacman -Qq 2>/dev/null | wc -l)\"; " +
            "s=$(basename \"$(getent passwd \"$(id -un)\" | cut -d: -f7)\"); " +
            "echo \"shell=$s $(\"$s\" --version 2>/dev/null | grep -oE '[0-9]+\\.[0-9]+(\\.[0-9]+)?' | head -1)\"; " +
            "echo \"wm=${XDG_CURRENT_DESKTOP:-Hyprland} $(hyprctl version -j 2>/dev/null | sed -n 's/.*\"tag\": *\"v\\{0,1\\}\\([^\"]*\\)\".*/\\1/p')\"; " +
            "echo \"cpu=$(sed -n 's/^model name[ \\t]*: //p' /proc/cpuinfo | head -1) ($(grep -c '^processor' /proc/cpuinfo))\"; " +
            "lspci 2>/dev/null | grep -E 'VGA compatible|3D controller|Display controller' | sed -E 's/^[^ ]+ [^:]+: /gpu=/; s/ \\(rev [0-9a-f]+\\)//'; " +
            "free -k | awk '/^Mem:/{printf \"mem=%.2f GiB / %.2f GiB (%d%%)\\n\", $3/1048576, $2/1048576, $3*100/$2}'"]
        stdout: StdioCollector { onStreamFinished: page.info = page.parseInfo(text) }
    }
    // the meters: one command every 2 s (SetSystem.qml's probe, kept as it is)
    Process {
        id: pLive
        running: !page.fx.live
        command: ["sh", "-c",
            "free -k | awk '/^Mem:/{printf \"%s %s|\", $3, $2} /^Swap:/{printf \"%s %s|\", $3, $2}'; " +
            "awk '{printf \"%s|\", $1}' /proc/loadavg; " +
            "ls -d /proc/[0-9]* | wc -l | tr -d '\\n'; printf '|'; " +
            "for h in /sys/class/hwmon/hwmon*; do n=$(cat $h/name 2>/dev/null); " +
            "case $n in k10temp|coretemp|zenpower|cpu_thermal|acpitz_cpu) " +
            "cat $h/temp1_input 2>/dev/null | tr -d '\\n'; break;; esac; done; printf '|'; " +
            "gpu=''; for h in /sys/class/hwmon/hwmon*; do n=$(cat $h/name 2>/dev/null); " +
            "case $n in amdgpu|nouveau|radeon|i915|nvidia) " +
            "gpu=$(cat $h/temp1_input 2>/dev/null); break;; esac; done; " +
            "printf '%s|' \"$gpu\"; " +
            "df -k --output=used,size / | tail -1 | tr -s ' ' | sed 's/^ //' | tr -d '\\n'; printf '|'; " +
            "awk '/VmRSS/{printf \"%s\", $2}' /proc/$PPID/status; printf '@'"]
        stdout: StdioCollector {
            onStreamFinished: {
                var recs = text.split("@").filter(r => r.indexOf("|") > 0);
                if (!recs.length) return;
                var a = recs[recs.length - 1].trim().split("|");
                var mem = (a[0] || "").trim().split(/\s+/), swp = (a[1] || "").trim().split(/\s+/), dsk = (a[6] || "").trim().split(/\s+/);
                page.live = { mem: [(+mem[0] || 0) / 1048576, (+mem[1] || 0) / 1048576], swap: [(+swp[0] || 0) / 1048576, (+swp[1] || 0) / 1048576],
                              disk: [(+dsk[0] || 0) / 1048576, (+dsk[1] || 0) / 1048576], load: +a[2] || 0, procs: +a[3] || 0,
                              cpuT: (+a[4] > 0) ? (+a[4] / 1000) : -1, gpuT: (+a[5] > 0) ? (+a[5] / 1000) : -1, selfMb: (+a[7] || 0) / 1024 };
            }
        }
    }
    Timer { interval: 2000; running: !page.fx.live; repeat: true; onTriggered: { pLive.running = false; pLive.running = true; } }
    Process {
        command: [page.sys.scriptDir + "/locale.sh", "list"]; running: !page.fx.live
        stdout: StdioCollector { onStreamFinished: {
            var out = String(text).trim().split("\n").map(l => l.split("|")).filter(p => p.length === 2 && p[0].length).map(p => {
                var n = Qt.locale(p[0]).nativeLanguageName; return { id: p[0], text: n ? n + " · " + p[0] : p[1] }; });
            if (out.length) page.locales = out; } }
    }
    // default browser (browser.sh) and charge limit (charge-limit), as SetSystem.qml
    Process {
        id: pBrowsers
        running: !page.fx.live
        command: ["sh", "-c", page.sys.scriptDir + "/browser.sh list; echo '--'; " + page.sys.scriptDir + "/browser.sh get"]
        stdout: StdioCollector { onStreamFinished: {
            var parts = String(text).split("--\n"), list = [];
            for (var l of (parts[0] || "").split("\n")) { var p = l.split("|"); if (p.length >= 2) list.push({ id: p[0], text: p[1] }); }
            page.browsers = list; page.browserCur = String(parts[1] || "").trim(); } }
    }
    Process { id: pBrowserSet; onRunningChanged: if (!running) { pBrowsers.running = false; pBrowsers.running = true; } }
    Process {
        id: pChargeFind
        running: !page.fx.live
        command: ["sh", "-c", "ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: { page.chargeFile = text.trim(); if (page.chargeFile) pChargeRead.running = true; } }
    }
    Process { id: pChargeRead; command: ["cat", page.chargeFile]; stdout: StdioCollector { onStreamFinished: page.chargeLimit = text.trim() } }
    Process { id: pChargeSet; onRunningChanged: if (!running) pChargeRead.running = true }

    // ---- update state (sys.*)
    readonly property bool updBusy: fx.updBusy !== undefined ? fx.updBusy : !!sys.updBusy
    readonly property bool updChecking: fx.updChecking !== undefined ? fx.updChecking : !!sys.updChecking
    readonly property bool updateAvailable: fx.updateAvailable !== undefined ? fx.updateAvailable : !!sys.updateAvailable
    readonly property string updStatus: fx.updStatus || sys.updStatus || "unknown"
    readonly property string updStep: fx.updStep || sys.updStep || ""
    readonly property int updProgress: fx.updProgress !== undefined ? fx.updProgress : (sys.updProgress || 0)
    readonly property string updSubject: fx.updSubject || sys.updSubject || ""
    readonly property string updError: fx.updError || sys.updError || ""
    readonly property string version: fx.version || sys.version || ""
    readonly property string build: fx.build || sys.updCurrent || ""
    function stepName(st) {
        return st === "download" ? "Downloading" : st === "selfupdate" ? "Updating the updater" : st === "backup" ? "Saving settings"
             : st === "install" ? "Installing" : st === "greeter" ? "Login screen" : st === "restore" ? "Restoring settings"
             : st === "voxtype_model" ? "Downloading the voice model" : st === "restart" ? "Restarting" : "Preparing";
    }

    component Meter: ColumnLayout {
        property string label: ""
        property string value: ""
        property real frac: 0
        property bool hot: false
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: parent.parent.label; color: page.t.fg
                   font { family: page.t.font; pixelSize: page.t.tBody } }
            Text { text: parent.parent.value; color: page.t.muted
                   font { family: page.t.font; pixelSize: page.t.tLabel } }
        }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: page.t.track
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, parent.parent.frac)); height: parent.height; radius: 2
                color: parent.parent.hot ? page.t.accent : page.t.accentOn
                Behavior on width { NumberAnimation { duration: page.t.dBase; easing.type: Easing.OutCubic } }
            }
        }
    }
    component Stat: ColumnLayout {
        property string value: ""
        property string caption: ""
        Layout.fillWidth: true; Layout.preferredWidth: 100
        spacing: 2
        Text { text: parent.value; color: page.t.fg; font { family: page.t.font; pixelSize: page.t.tEmph; weight: Font.Bold } }
        Text { text: parent.caption; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption }
    }

    // ================================================================== the machine
    PsFetch { sys: page.sys; info: page.info }

    // ================================================================== language
    PsGroup {
        sys: page.sys
        SetPick { sys: page.sys; label: "Language"; searchable: true; options: page.locales; value: page.sys.cfg.lang; onPicked: id => page.sys.setLang(id) }
    }

    // ================================================================== updates
    PsGroup {
        sys: page.sys
        title: "Updates"
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                    text: page.updBusy ? "Updating… " + page.stepName(page.updStep)
                        : page.updChecking ? "Checking…"
                        : page.updateAvailable ? "A new version is available"
                        : page.updStatus === "current" ? "You have the latest version"
                        : page.updStatus === "offline" ? "Can't reach the update server"
                        : page.updStatus === "unknown" ? "Version unknown: not installed with the installer"
                        : "Checking…"
                    color: page.updateAvailable ? page.t.accentSubtle : page.t.fg
                    font { family: page.t.font; pixelSize: page.t.tBody }
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                    visible: text.length > 0
                    text: page.updError.length ? page.updError : page.updateAvailable ? page.updSubject
                        : "Panacea " + page.version + (page.build.length ? "  ·  build " + page.build.substring(0, 7) : "")
                    color: page.updError.length ? page.t.accentText : page.t.muted
                    font { family: page.t.font; pixelSize: page.t.tCaption }
                }
            }
            PkButton { sys: page.sys; small: true; text: page.updChecking ? "Checking…" : "Check"; enabled: !page.updChecking
                       visible: !page.updBusy && !page.updateAvailable; onClicked: page.sys.checkUpdate() }
            PkTextButton { sys: page.sys; text: "Check"; enabled: !page.updChecking
                           visible: !page.updBusy && page.updateAvailable; onClicked: page.sys.checkUpdate() }
            PkButton { sys: page.sys; small: true; kind: "primary"; text: page.updBusy ? "Working…" : "Update"; enabled: !page.updBusy
                       visible: page.updateAvailable || page.updBusy; onClicked: page.sys.applyUpdate() }
        }
        ColumnLayout {   // the stages, not bytes: update.sh knows its steps, not its size
            Layout.fillWidth: true
            visible: page.updBusy
            spacing: 8
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: page.t.track
                Rectangle { height: parent.height; radius: 2; color: page.t.accentOn
                            width: parent.width * Math.max(0.04, page.updProgress / 100)
                            Behavior on width { NumberAnimation { duration: page.t.dBase; easing.type: Easing.OutCubic } } }
            }
            RowLayout {
                Layout.fillWidth: true
                Note { text: page.stepName(page.updStep) }
                Text { text: Math.max(1, page.updProgress) + "%"; color: page.t.muted; font { family: page.t.font; pixelSize: page.t.tCaption } }
            }
        }
        Note { text: "Settings, shortcuts and wallpapers stay put: they are set aside before the install and come back after." }
    }

    // ================================================================== right now
    PsGroup {
        sys: page.sys
        title: "Right now"
        Meter { label: "System memory"; value: page.live.mem[0].toFixed(1) + " / " + page.live.mem[1].toFixed(1) + " GiB"
                frac: page.live.mem[1] > 0 ? page.live.mem[0] / page.live.mem[1] : 0 }
        Meter { visible: page.live.swap[1] > 0; label: "Swap"; value: page.live.swap[0].toFixed(1) + " / " + page.live.swap[1].toFixed(1) + " GiB"
                frac: page.live.swap[1] > 0 ? page.live.swap[0] / page.live.swap[1] : 0 }
        Meter { label: "Disk /"; value: page.live.disk[0].toFixed(0) + " / " + page.live.disk[1].toFixed(0) + " GiB"
                frac: page.live.disk[1] > 0 ? page.live.disk[0] / page.live.disk[1] : 0 }
        Meter { visible: page.live.cpuT >= 0; label: "Processor temperature"; value: page.live.cpuT.toFixed(0) + " °C"
                frac: page.live.cpuT / 100; hot: page.live.cpuT >= 85 }
        Meter { visible: page.live.gpuT >= 0; label: "Graphics temperature"; value: page.live.gpuT.toFixed(0) + " °C"
                frac: page.live.gpuT / 100; hot: page.live.gpuT >= 85 }
        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: 2
            spacing: 12
            Stat { value: page.live.load.toFixed(2); caption: "Load" }
            Stat { value: page.live.selfMb.toFixed(0) + " MiB"; caption: "Panacea itself" }
            Stat { value: String(page.live.procs); caption: "Processes" }
        }
    }

    // ================================================================== default browser
    PsGroup {
        sys: page.sys
        visible: page.browsers.length > 0
        title: "Default browser"
        SetPick { sys: page.sys; label: "Open links in"; options: page.browsers; value: page.browserCur
                  onPicked: id => { page.browserCur = id; pBrowserSet.command = ["sh", "-c", page.sys.scriptDir + "/browser.sh set \"$1\"", "_", id]; pBrowserSet.running = true; } }
    }

    // ================================================================== battery
    PsGroup {
        sys: page.sys
        visible: page.chargeFile !== ""
        title: "Battery"
        SetSelect { sys: page.sys; label: "Stop charging at"
                    options: [{ id: "60", text: "60%" }, { id: "80", text: "80%" }, { id: "90", text: "90%" }, { id: "100", text: "100%" }]
                    value: page.chargeLimit
                    onPicked: id => { page.chargeLimit = id; pChargeSet.command = [Quickshell.env("HOME") + "/.config/hypr/custom/bin/charge-limit", "set", id]; pChargeSet.running = true; } }
        Note { text: "A lower limit keeps the battery healthy when the laptop stays plugged in. It is applied again after every restart and sleep." }
    }

    // ================================================================== reset
    PsGroup {
        sys: page.sys
        title: "Reset"
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: page.armed ? "Tap again: every setting goes back to the factory value." : "Put every setting back to the factory value. Shortcuts stay as they are."
                color: page.armed ? page.t.accentText : page.t.soft
                font { family: page.t.font; pixelSize: page.t.tBody }
            }
            PkButton { sys: page.sys; small: true; kind: page.armed ? "danger" : "secondary"; text: page.armed ? "Reset now" : "Reset all"
                       onClicked: { if (page.armed) { page.sys.resetCfg(); page.armed = false; } else { page.armed = true; disarm.restart(); } } }
        }
    }
}
