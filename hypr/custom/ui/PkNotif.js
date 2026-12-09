.pragma library
// Panacea kit - who a notification is from (BUILD-SPEC "Notifications"): no "Panacea" text in any of
// them. "Panacea Claude" is the island chat's own Claude (approve-mcp.py, a finished reply): the
// critter, named "Claude". Claude Code and other Claude sessions ("Claude Code", "Claude", old
// "Panacea Claude Code") are ordinary app notifications with the real Claude logo.
// The island chat's other labs ("Panacea Grok"...): a finished reply or an approval from that model. They are "critter"-kind
// notifications too (same pill, asks, click-to-chat), shown with the lab's own animated mark (PkLabMark), named after the lab.
var LABS = { "AI": "ai", "Grok": "grok", "ChatGPT": "openai", "Gemini": "gemini", "GitHub Copilot": "copilot", "OpenRouter": "other" };
function lab(app) {
    var m = /^Panacea (.+)$/.exec(String(app || ""));
    return m && LABS[m[1]] ? LABS[m[1]] : "";
}
function kind(app) {
    var a = String(app || "");
    if (a === "Panacea Claude" || lab(a)) return "critter";
    if (/^(Panacea )?Claude( Code)?$/.test(a) || a === "claude-code") return "claude";
    return "";
}
function label(app) {
    var a = String(app || "");
    if (a === "Panacea Claude") return "AI";
    if (lab(a)) return a.replace(/^Panacea\s+/, "");
    if (a === "Claude" || a === "Panacea Claude Code" || a === "claude-code") return "Claude Code";
    return a.replace(/^Panacea\b\s*/, "");
}
// "Claude Code · dotfiles": the session's folder (agent-notify / agent-approval send it as the
// x-panacea-project hint)
function caption(app, project) {
    return [label(app), String(project || "")].filter(function (x) { return x; }).join(" · ");
}
