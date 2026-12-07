.pragma library
// Panacea kit - one icon per feature (BUILD-SPEC "Same thing = same icon everywhere"). Every place
// that shows a feature (the island's page tab, Home's quick actions and tiles, the launcher, the
// settings groups, toasts) takes its PkIcon name from here, so Updates is the same arrow in the tab
// and on Home, never a box in one and an arrow in the other. Keys are the shell's page ids.
// Brand marks (Claude, Zen, Discord) are not here: they are their real logos.

var icons = {
    main: "home",
    files: "folder",
    tasks: "gauge",
    vault: "key",               // Passwords (Proton Pass)
    updates: "arrow-circle-down",
    night: "sun-dim",           // Night light
    awake: "coffee",
    keepfocus: "cursor-click",
    editor: "note-pencil",
    calc: "calculator",
    screen: "selection",        // screenshots / screen tools
    logs: "scroll",
    record: "record",
    vpn: "shield-check",
    wifi: "wifi-high",
    netmenu: "wifi-high",
    bt: "bluetooth",
    notif: "bell",
    dnd: "moon",                // Focus / do not disturb
    audio: "speaker-high",
    power: "power",
    battery: "battery-high",
    cal: "calendar-blank",
    clip: "clipboard-text",
    agents: "robot",
    bots: "robot",
    launcher: "squares-four",
    startup: "rocket-launch",
    openwith: "app-window",
    traymenu: "dots-three",
    settings: "gear-six",
    lock: "lock-simple",
    discord: "discord-logo"
};

function icon(feature) { return icons[feature] || "circle"; }
