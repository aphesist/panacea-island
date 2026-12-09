import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Bridges ~/.local/bin/panacea-spotify (Web API + GNOME keyring) with live MPRIS (sys.player).
// Zero background polling while closed; refreshes on view open, track change, or explicit action.
Item {
    id: be
    property var sys
    visible: false

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/panacea-spotify"

    // Account status
    property bool loaded: false
    property bool signedIn: false
    property string clientId: ""
    property string user: ""
    property string product: ""
    property bool mprisRunning: false
    property string redirectUri: "http://127.0.0.1:8889/callback"
    property bool authBusy: false
    property string authError: ""

    // Library data
    property bool loading: false
    property var playlists: []
    property var albums: []
    property var liked: []
    property var queue: []
    property var devices: []

    // Web API playback extras (MPRIS drives instant local updates when Spotify is playing)
    property var apiPlayback: null
    property bool likedCurrent: false

    // Live merged Now Playing properties — strictly Spotify's own MPRIS player (never browser/YouTube)
    readonly property var mp: {
        var list = (Mpris.players && Mpris.players.values) ? Mpris.players.values : [];
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (!p) continue;
            var id = (String(p.identity || "") + " " + String(p.dbusName || "") + " " + String(p.desktopEntry || "")).toLowerCase();
            if (id.indexOf("spotify") >= 0) return p;
        }
        return null;
    }
    readonly property bool hasMpris: !!(mp && String(mp.trackTitle || "").length > 0)
    readonly property var apiTrack: (apiPlayback && apiPlayback.track) ? apiPlayback.track : null
    readonly property bool hasTrack: hasMpris || !!apiTrack
    readonly property string title: hasMpris ? String(mp.trackTitle || "") : (apiTrack ? String(apiTrack.name || "") : "")
    readonly property string artist: hasMpris ? String(mp.trackArtist || "") : (apiTrack ? String(apiTrack.artist || "") : "")
    readonly property string album: hasMpris ? String(mp.trackAlbum || "") : (apiTrack ? String(apiTrack.album || "") : "")
    readonly property string art: hasMpris ? String(mp.trackArtUrl || "") : (apiTrack ? String(apiTrack.image || "") : "")
    readonly property bool playing: hasMpris ? !!mp.isPlaying : !!(apiPlayback && apiPlayback.playing)
    readonly property real positionSec: hasMpris ? Math.max(0, mp.position || 0) : (apiPlayback ? (apiPlayback.progressMs || 0) / 1000 : 0)
    readonly property real lengthSec: hasMpris ? Math.max(0, mp.length || 0) : (apiTrack ? (apiTrack.durationMs || 0) / 1000 : 0)
    readonly property string trackId: apiTrack ? String(apiTrack.id || "") : ""
    readonly property bool shuffle: !!(apiPlayback && apiPlayback.shuffle)
    readonly property string repeatMode: apiPlayback ? String(apiPlayback.repeat || "off") : "off"
    readonly property string activeDeviceName: {
        if (apiPlayback && apiPlayback.deviceName) return String(apiPlayback.deviceName);
        for (var i = 0; i < devices.length; i++) if (devices[i].active) return String(devices[i].name || "");
        return "This laptop";
    }
    readonly property string activeDeviceType: {
        if (apiPlayback && apiPlayback.deviceType) return String(apiPlayback.deviceType);
        for (var i = 0; i < devices.length; i++) if (devices[i].active) return String(devices[i].type || "");
        return "computer";
    }

    // Search state
    property bool searching: false
    property var searchTracks: []
    property var searchAlbums: []
    property var searchPlaylists: []

    // Drill-down state (opened playlist or album)
    property bool drillOpen: false
    property bool drillLoading: false
    property string drillTitle: ""
    property string drillSub: ""
    property string drillImage: ""
    property string drillContextUri: ""
    property var drillTracks: []

    Component.onCompleted: refreshStatus()

    function _parse(txt) {
        try { return JSON.parse(String(txt || "").trim()); } catch (e) { return null; }
    }

    function _applyStatus(d) {
        if (!d) return;
        be.loaded = true;
        be.signedIn = !!d.signedIn;
        be.clientId = String(d.clientId || "");
        be.user = String(d.user || "");
        be.product = String(d.product || "");
        be.mprisRunning = !!d.mpris;
        if (d.redirectUri) be.redirectUri = String(d.redirectUri);
    }

    Process {
        id: pStatus
        command: [be.helper, "status"]
        stdout: StdioCollector { onStreamFinished: be._applyStatus(be._parse(text)) }
    }
    function refreshStatus() {
        if (pStatus.running) return;
        pStatus.running = true;
    }

    Process {
        id: pClientId
        stdout: StdioCollector { onStreamFinished: be._applyStatus(be._parse(text)) }
    }
    function saveClientId(cid) {
        pClientId.command = [be.helper, "set-client-id", String(cid || "").trim()];
        pClientId.running = false;
        pClientId.running = true;
    }

    Process {
        id: pLogin
        stdout: StdioCollector {
            onStreamFinished: {
                be.authBusy = false;
                var d = be._parse(text);
                if (d && d.ok) {
                    be.authError = "";
                    be._applyStatus(d);
                    be.refreshLibrary();
                } else {
                    be.authError = (d && d.error) ? String(d.error) : "Sign-in failed.";
                }
            }
        }
    }
    function login() {
        if (pLogin.running) return;
        be.authBusy = true;
        be.authError = "";
        pLogin.command = [be.helper, "login"];
        pLogin.running = true;
    }

    Process {
        id: pLogout
        stdout: StdioCollector {
            onStreamFinished: {
                be._applyStatus(be._parse(text));
                be.playlists = []; be.albums = []; be.liked = [];
                be.queue = []; be.devices = []; be.apiPlayback = null;
                be.drillOpen = false;
            }
        }
    }
    function logout() {
        pLogout.command = [be.helper, "logout"];
        pLogout.running = false;
        pLogout.running = true;
    }

    Process {
        id: pLib
        command: [be.helper, "library"]
        stdout: StdioCollector {
            onStreamFinished: {
                be.loading = false;
                var d = be._parse(text);
                if (!d) return;
                if (d.signedIn !== undefined) be.signedIn = !!d.signedIn;
                if (!d.ok) return;
                be.apiPlayback = d.playback || null;
                be.likedCurrent = !!d.likedCurrent;
                be.playlists = d.playlists || [];
                be.albums = d.albums || [];
                be.liked = d.liked || [];
                be.queue = d.queue || [];
                be.devices = d.devices || [];
            }
        }
    }
    function refreshLibrary() {
        if (!be.signedIn) { refreshStatus(); return; }
        if (pLib.running) return;
        be.loading = true;
        pLib.running = true;
    }

    Process {
        id: pSearch
        stdout: StdioCollector {
            onStreamFinished: {
                be.searching = false;
                var d = be._parse(text);
                if (!d) return;
                be.searchTracks = d.tracks || [];
                be.searchAlbums = d.albums || [];
                be.searchPlaylists = d.playlists || [];
            }
        }
    }
    function search(query) {
        var q = String(query || "").trim();
        if (!q.length) {
            be.searchTracks = []; be.searchAlbums = []; be.searchPlaylists = [];
            be.searching = false;
            return;
        }
        be.searching = true;
        pSearch.command = [be.helper, "search", q];
        pSearch.running = false;
        pSearch.running = true;
    }

    Process {
        id: pDrill
        stdout: StdioCollector {
            onStreamFinished: {
                be.drillLoading = false;
                var d = be._parse(text);
                if (!d || !d.ok) return;
                be.drillTitle = String(d.title || be.drillTitle);
                be.drillSub = String(d.subtitle || "");
                be.drillImage = String(d.image || be.drillImage);
                be.drillContextUri = String(d.contextUri || be.drillContextUri);
                be.drillTracks = d.tracks || [];
            }
        }
    }
    function openPlaylist(pl) {
        if (!pl || !pl.id) return;
        be.drillOpen = true;
        be.drillLoading = true;
        be.drillTitle = String(pl.name || "");
        be.drillSub = pl.count ? (pl.count + " tracks") : "";
        be.drillImage = String(pl.image || "");
        be.drillContextUri = String(pl.uri || "");
        be.drillTracks = [];
        pDrill.command = [be.helper, "playlist-tracks", String(pl.id)];
        pDrill.running = false;
        pDrill.running = true;
    }
    function openAlbum(al) {
        if (!al || !al.id) return;
        be.drillOpen = true;
        be.drillLoading = true;
        be.drillTitle = String(al.name || "");
        be.drillSub = [al.artist, al.year].filter(function (x) { return x; }).join("  ·  ");
        be.drillImage = String(al.image || "");
        be.drillContextUri = String(al.uri || "");
        be.drillTracks = [];
        pDrill.command = [be.helper, "album-tracks", String(al.id)];
        pDrill.running = false;
        pDrill.running = true;
    }
    function closeDrill() {
        be.drillOpen = false;
    }

    Process {
        id: pAct
        onExited: if (be.signedIn) actRefresh.restart()
    }
    Timer { id: actRefresh; interval: 450; onTriggered: be.refreshLibrary() }

    function _act(args) {
        pAct.command = [be.helper].concat(args);
        pAct.running = false;
        pAct.running = true;
    }
    function togglePlay() {
        if (hasMpris && mp && mp.canTogglePlaying) { mp.togglePlaying(); return; }
        _act(["toggle"]);
    }
    function next() {
        if (hasMpris && mp && mp.canGoNext) { mp.next(); return; }
        _act(["next"]);
    }
    function prev() {
        if (hasMpris && mp && mp.canGoPrevious) { mp.previous(); return; }
        _act(["prev"]);
    }
    function seekRatio(r) {
        var frac = Math.max(0, Math.min(1, r));
        if (lengthSec <= 0) return;
        var sec = frac * lengthSec;
        if (hasMpris && mp && mp.canSeek) { mp.position = sec; return; }
        _act(["seek", String(Math.round(sec * 1000))]);
    }
    function toggleShuffle() {
        if (!signedIn) return;
        _act(["shuffle", shuffle ? "0" : "1"]);
    }
    function cycleRepeat() {
        if (!signedIn) return;
        var nxt = repeatMode === "off" ? "context" : repeatMode === "context" ? "track" : "off";
        _act(["repeat", nxt]);
    }
    function toggleLike() {
        if (!signedIn || !trackId) return;
        var nextVal = !likedCurrent;
        likedCurrent = nextVal;
        _act(["like", trackId, nextVal ? "1" : "0"]);
    }
    function selectDevice(devId) {
        if (!signedIn || !devId) return;
        _act(["device", String(devId)]);
    }
    function playContext(contextUri) {
        if (!signedIn || !contextUri) return;
        _act(["play", JSON.stringify({ context_uri: String(contextUri) })]);
    }
    function playTrack(trackUri, contextUri) {
        if (!signedIn || !trackUri) return;
        var body = contextUri
            ? { context_uri: String(contextUri), offset: { uri: String(trackUri) } }
            : { uris: [String(trackUri)] };
        _act(["play", JSON.stringify(body)]);
    }
}
