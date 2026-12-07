.pragma library
// Navigation memory shared by the island's pages (a .pragma library: one copy per engine, so
// every page that imports it sees the same values). IslandToasts.qml (always loaded) keeps
// page / prevPage / prevExpanded current; Files writes mediaOrigin before it opens a picture,
// and the viewer hands back filesRestore when it closes (build 7).
var page = "";            // the island's current page
var prevPage = "";        // the page before it
var prevExpanded = false; // was the island open when the page last changed
var mediaOrigin = null;   // { page: "files", dir: "...", y: 0 } or { page: "chat" }
var filesRestore = null;  // { dir: "...", y: 0, select: "/path" }: Files reads it once on load
