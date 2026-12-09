#!/usr/bin/env node
// Panacea <-> boopis bots bridge. Run by the island (BotsLink.qml) while Settings > Bots is on.
// No dependencies: Node's own http, net and WebSocket.
//
// Two ways into boopis (docs/LOCAL-API.md in boopis, 0.1.9+):
//   1. the LOCAL API, boopis's loopback endpoint for other clients (Settings > Local API in boopis,
//      off by default): <app data>/client-endpoint ({url}) and <app data>/client-token (bearer,
//      0600, new at every boopis start). It gives the roster with looks, every bot's presence
//      (the app, cron runs, room turns), notifications, the approvals inbox (answer once|deny),
//      a bot's conversation as the app shows it (read + follow), say into it, rooms + say into a
//      room. One Server-Sent Events stream keeps it current.
//   2. the engine's GATEWAY (control socket <engine>/gateway.sock -> single-use ticket -> WebSocket)
//      for what the endpoint does not carry: a room's log and state (groups.log / groups.state /
//      groups.changed, also last activity from each bot's newest room message), what a running session is about
//      (session.active_list title) and Stop (session.interrupt), on the bot's own link.
// The token and tickets never leave this process: not on stdout, not in a log, not in an argv.
//
// stdout, one JSON object per line (what BotsLink.qml reads):
//   {"t":"link","up":false,"why":"closed"|"off"|"nohome"|"error","detail":...,"running":bool}   running: the boopis app is open
//   {"t":"bots","bots":[{id,name,role,model,shape,color,reaction,word,attention,activity,source,since,summary,last,lastAt}]}
//   {"t":"bot","id",...changed fields}                        state of one bot changed
//   {"t":"thread","bot","session","messages":[{id,who,text,done,at}]}   a bot's conversation, read
//   {"t":"msg","bot","id","who":"you"|<bot>,"text","done","at"}         a thread message (done:false = streaming)
//   {"t":"tool","bot","name","done"}  {"t":"steps","bot","clear":true}  the tool steps of the turn in progress
//   {"t":"approval","bot","id","command","description","choices","answerable","timeout","origin","state"}
//   {"t":"settled","bot","id","by"}
//   {"t":"rooms","rooms":[{id,name,members}]}  {"t":"roomlog","room","events":[{who,text,seq}]}
//   {"t":"roomstate","room","working":[ids],"round","waiting"}
//   {"t":"roomping","room","unseen":N,"last":{seq,who,text,at}|null,"seen":seq}   room messages that @mention you, not yet seen
//   {"t":"notify","bot","kind","title","body","at","room"}      a reply / cron run / error to show
//   {"t":"error","cmd","code","detail"}                        a refused call, in boopis's own words
// stdin, one JSON object per line:
//   {"cmd":"send","bot","text"}  {"cmd":"approve","bot","id","choice":"once|deny"}
//   {"cmd":"interrupt","bot"}    {"cmd":"thread","bot"}  {"cmd":"room","room"}
//   {"cmd":"roomSend","room","text"}  {"cmd":"refresh"}  {"cmd":"seen","room"}   (the room is on screen: its pings are read)
import { request } from "node:http";
import { createConnection } from "node:net";
import { createInterface } from "node:readline";
import { existsSync, mkdirSync, readdirSync, readFileSync, readlinkSync, renameSync, statSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const DATA = process.env.BOOPIS_DATA || join(process.env.XDG_DATA_HOME || join(homedir(), ".local/share"), "dev.aphesist.boopis");
const ROOT = join(DATA, "engine");
// is the boopis app itself open (pacman build or AppImage), whether or not its Local API is on
function appRunning() {
  for (const p of readdirSync("/proc")) {
    if (p.charCodeAt(0) > 57) continue;
    try { if (/\/usr\/bin\/boopis$|\/boopis[^/]*\.AppImage$/i.test(readlinkSync("/proc/" + p + "/exe"))) return true; } catch {}
  }
  return false;
}
const out = o => process.stdout.write(JSON.stringify(o.t === "link" ? { ...o, running: !!o.up || appRunning() } : o) + "\n");
const REACT = { idle: "", listening: "listening", thinking: "thinking", working: "working", compute: "running",
                speaking: "replying", needs: "needs you", done: "done", error: "failed", sleeping: "asleep" };
const BUSY = new Set(["listening", "thinking", "working", "compute", "speaking", "needs"]);
const hidden = name => name === "default" || name.startsWith("archived--");

// a time from boopis (unix seconds, ms or ISO) as ms, 0 if none
function toMs(v) {
  if (v == null || v === "") return 0;
  if (typeof v === "number") return v < 1e12 ? Math.round(v * 1000) : v;
  const n = Date.parse(v); return isNaN(n) ? 0 : n;
}
const firstLine = (s, n = 200) => String(s || "").split("\n").map(x => x.trim()).find(Boolean)?.slice(0, n) || "";

// ---- the conversation each bot is talked to in ------------------------------------------------------
// boopis 0.1.9 resolves session "latest" from profiles.list's canonical_session / last_session, which the
// engine leaves out for named profiles (B23): every say "latest" would start a new conversation and reading
// "latest" is always no_conversation. So the island remembers the stored id say answered with, per bot.
const STATE = join(process.env.XDG_STATE_HOME || join(homedir(), ".local/state"), "panacea-island", "boopis-threads.json");
let threadOf = {};
try { threadOf = JSON.parse(readFileSync(STATE, "utf8")) || {}; } catch {}
function saveThreads() {
  try { mkdirSync(join(STATE, ".."), { recursive: true }); writeFileSync(STATE + ".tmp", JSON.stringify(threadOf)); renameSync(STATE + ".tmp", STATE); } catch {}
}
function remember(bot, sid) { if (sid && threadOf[bot] !== sid) { threadOf[bot] = sid; saveThreads(); } }
function forget(bot) { if (threadOf[bot]) { delete threadOf[bot]; saveThreads(); } }

// ---- the local API ------------------------------------------------------------------------------
let api = null;                  // {host, port, token}
function readApi() {
  const ep = JSON.parse(readFileSync(join(DATA, "client-endpoint"), "utf8"));
  const tf = join(DATA, "client-token");
  if (statSync(tf).mode & 0o077) throw Object.assign(new Error("the token file is readable by others"), { code: "token_mode" });
  const token = readFileSync(tf, "utf8").trim();
  const u = new URL(ep.url);
  if (u.hostname !== "127.0.0.1" && u.hostname !== "localhost") throw new Error("not a loopback endpoint");
  return { host: u.hostname, port: Number(u.port), token };
}
class ApiError extends Error { constructor(status, code, message) { super(message); this.status = status; this.code = code; } }
function http(method, path, body) {
  return new Promise((resolve, reject) => {
    if (!api) return reject(new ApiError(0, "no_endpoint", "boopis's local API is not on"));
    const data = body === undefined ? null : Buffer.from(JSON.stringify(body));
    const headers = { Authorization: "Bearer " + api.token, Connection: "close" };
    if (data) { headers["Content-Type"] = "application/json"; headers["Content-Length"] = data.length; }
    const req = request({ host: api.host, port: api.port, method, path, headers, timeout: 15000 }, res => {
      let buf = "";
      res.setEncoding("utf8");
      res.on("data", d => buf += d);
      res.on("end", () => {
        let j = null; try { j = JSON.parse(buf); } catch {}
        if (res.statusCode === 200 && j && !j.error) resolve(j);
        else reject(new ApiError(res.statusCode, j?.error?.code || "http_" + res.statusCode, j?.error?.message || "boopis answered " + res.statusCode));
      });
    });
    req.on("timeout", () => req.destroy(new ApiError(0, "timeout", "boopis did not answer in time")));
    req.on("error", e => reject(e instanceof ApiError ? e : new ApiError(0, e.code || "network", String(e.message || e))));
    if (data) req.write(data);
    req.end();
  });
}
const get = p => http("GET", p);
const post = (p, b) => http("POST", p, b);
const enc = encodeURIComponent;

// ---- the gateway (control socket -> ticket -> WebSocket) ------------------------------------------
function control(home, req) {
  return new Promise((resolve, reject) => {
    const sock = createConnection(join(home, "gateway.sock"));
    let buf = "";
    const t = setTimeout(() => { sock.destroy(); reject(new Error("timeout")); }, 2000);
    sock.on("connect", () => sock.write(JSON.stringify({ protocol: 1, id: 1, ...req }) + "\n"));
    sock.on("data", d => {
      buf += d;
      const nl = buf.indexOf("\n");
      if (nl < 0) return;
      clearTimeout(t); sock.end();
      try { const m = JSON.parse(buf.slice(0, nl)); m.error ? reject(new Error(m.error.message || "refused")) : resolve(m.result); }
      catch (e) { reject(e); }
    });
    sock.on("error", e => { clearTimeout(t); reject(e); });
  });
}
async function dial(home) {
  // one gateway serves every profile (gateway.multiplex_profiles): its socket is the root home's, and a
  // profile's link is a ticket bound to that profile (served_profiles), see LOCAL-API.md
  const id = await control(ROOT, { verb: "identify" });
  if (id.state !== "ready") throw new Error("gateway " + id.state);
  const served = id.served_profiles || [];
  const p = served.find(s => s.home === home) || (home === ROOT && served.length === 1 ? served[0] : null);
  if (!p) throw new Error("the gateway does not serve " + home);
  const r = await control(ROOT, { verb: "session-ticket", params: { profile_id: p.profile_id, instance_id: id.instance_id, purpose: "interactive" } });
  const url = id.api_origin.replace(/^http/, "ws").replace(/\/$/, "") + "/api/ws";
  if (!/^ws:\/\/(127\.0\.0\.1|localhost|\[::1\])[:/]/.test(url)) throw new Error("not a loopback gateway");
  return { url, protocols: ["hermes-gateway-v1", "hermes-gateway-ticket." + r.ticket] };
}
class Link {
  constructor(home) { this.home = home; this.ws = null; this.next = 1; this.wait = new Map(); this.onEvent = () => {}; this.onClose = null; }
  async open() {
    const d = await dial(this.home);
    await new Promise((ok, bad) => {
      const ws = new WebSocket(d.url, d.protocols);
      ws.onopen = () => { this.ws = ws; ok(); };
      ws.onerror = () => bad(new Error("websocket refused"));
      ws.onclose = () => { this.ws = null; for (const r of this.wait.values()) r.bad(new Error("closed")); this.wait.clear(); this.onClose && this.onClose(); };
      ws.onmessage = ev => this.frame(ev.data);
    });
    await this.call("runtime.describe", {});
    return this;
  }
  frame(raw) {
    let f; try { f = JSON.parse(raw); } catch { return; }
    if (f.id !== undefined && this.wait.has(f.id)) {
      const w = this.wait.get(f.id); this.wait.delete(f.id);
      f.error ? w.bad(Object.assign(new Error(f.error.message), { code: f.error.code })) : w.ok(f.result);
    } else if (f.method === "event" && f.params) this.onEvent(f.params);
    else if (f.method && f.id !== undefined && this.ws)     // a server request (clarify, secret, sudo...): not ours to answer
      this.ws.send(JSON.stringify({ jsonrpc: "2.0", id: f.id, error: { code: -32601, message: "the island does not answer " + f.method } }));
  }
  call(method, params) {
    return new Promise((ok, bad) => {
      if (!this.ws) return bad(new Error("not connected"));
      const id = this.next++;
      this.wait.set(id, { ok, bad });
      this.ws.send(JSON.stringify({ jsonrpc: "2.0", id, method, params }));
      setTimeout(() => { if (this.wait.delete(id)) bad(new Error("timeout: " + method)); }, 20000);
    });
  }
}
let user = null;                 // the root profile's link: room logs and state
const botLinks = new Map();      // bot -> Promise<Link>: active_list, interrupt
async function userLink() {
  if (user && user.ws) return user;
  const l = await new Link(ROOT).open();
  l.onClose = () => { if (user === l) user = null; };
  // groups.changed {room_ids?}: the rooms whose log or status moved (none named: every room)
  l.onEvent = ev => { if (ev.type === "groups.changed") for (const r of ev.payload?.room_ids || Object.keys(roomNames)) roomSoon(r); };
  return (user = l);
}
function botLink(id) {
  let p = botLinks.get(id);
  if (!p) {
    p = new Link(join(ROOT, "profiles", id)).open().then(l => { l.onClose = () => botLinks.delete(id); return l; });
    p.catch(() => botLinks.delete(id));
    botLinks.set(id, p);
  }
  return p;
}

// ---- state ----------------------------------------------------------------------------------------
const bots = new Map();          // id -> the bot row BotsLink.qml reads
const pending = new Map();       // approval id -> state
let roomNames = {}, openRoom = "";
// @mentions of you in a room ("@user", "@you", "@owner"): the island marks the room and highlights the message.
// The newest seq you've seen per room is kept across restarts; at first, what came before your own last message.
const MENTION = /(^|[^\w@])@(user|you|owner|human)\b/i;
const SEEN = join(STATE, "..", "boopis-seen.json");
let seenOf = {};
try { seenOf = JSON.parse(readFileSync(SEEN, "utf8")) || {}; } catch {}
function saveSeen() { try { mkdirSync(join(SEEN, ".."), { recursive: true }); writeFileSync(SEEN + ".tmp", JSON.stringify(seenOf)); renameSync(SEEN + ".tmp", SEEN); } catch {} }
const lastSeq = {}, pingNotified = {};
function roomPings(room, events) {
  if (events.length) lastSeq[room] = events[events.length - 1].seq;
  if (!(room in seenOf)) {              // first time: everything up to your own last message counts as seen
    const mine = events.filter(e => e.who === "you");
    seenOf[room] = mine.length ? mine[mine.length - 1].seq : 0; saveSeen();
  }
  const unseen = events.filter(e => e.who !== "you" && e.seq > seenOf[room] && MENTION.test(e.text || ""));
  const last = unseen.length ? unseen[unseen.length - 1] : null;
  out({ t: "roomping", room, unseen: unseen.length, last, seen: seenOf[room] || 0 });
  if (last && last.seq > (pingNotified[room] || seenOf[room])) {
    pingNotified[room] = last.seq;
    const b = bots.get(last.who);
    out({ t: "notify", bot: last.who, kind: "mention", title: (b ? b.name : last.who) + " in " + (roomNames[room] || room),
          body: (String(last.text || "").split("\n").map(x => x.trim()).find(x => MENTION.test(x)) || firstLine(last.text)).slice(0, 240), at: last.at || Date.now(), room });
  }
}

function setBot(id, patch) {
  const b = bots.get(id); if (!b) return;
  const changed = {};
  for (const k of Object.keys(patch)) if (b[k] !== patch[k]) { b[k] = patch[k]; changed[k] = patch[k]; }
  if (Object.keys(changed).length) out({ t: "bot", id, ...changed });
}

function presenceFields(p, prev) {
  const state = p.state || "idle";
  const f = { reaction: state, word: REACT[state] ?? "", attention: state === "needs", activity: p.activity || "",
              source: p.source || "", session: p.session_id || "" };
  if (BUSY.has(state) && !(prev && BUSY.has(prev.reaction))) f.since = p.at || Date.now();
  if (!BUSY.has(state) && state !== "done") f.summary = "";
  return f;
}

// what a running turn is about: the live session's title (or the prompt) from the bot's own link
async function summarize(id) {
  const b = bots.get(id); if (!b || !BUSY.has(b.reaction)) return;
  try {
    const l = await botLink(id);
    const r = await l.call("session.active_list", {});
    const rows = (r.sessions || []).filter(s => s.status !== "idle");
    const row = rows.find(s => b.session && (s.id === b.session || s.session_key === b.session)) || (rows.length === 1 ? rows[0] : null);
    if (!row) return;
    let s = String(row.title || "").trim();
    const g = /^Group:\s*(.+)$/.exec(s);
    if (g) s = "In " + (roomNames[g[1]] || g[1]);
    if (!s) s = firstLine(row.preview, 80);
    if (s && BUSY.has(bots.get(id)?.reaction)) { bots.get(id).task = s; setBot(id, { summary: s }); }
  } catch {}
}

function onPresence(p) {
  const id = p.profile, b = bots.get(id);
  if (!b) return;
  const prevAct = b.activity, prevState = b.reaction;
  const f = presenceFields(p, b);
  setBot(id, f);
  // the turn's tool steps, from the tool names presence carries while working / compute
  if (prevAct && prevAct !== f.activity) out({ t: "tool", bot: id, name: prevAct, done: true });
  if (f.activity && f.activity !== prevAct) out({ t: "tool", bot: id, name: f.activity, done: false });
  if (!BUSY.has(f.reaction) && f.reaction !== "done") out({ t: "steps", bot: id, clear: true });
  if (BUSY.has(f.reaction) && (!BUSY.has(prevState) || !b.summary)) summarize(id);
  if (BUSY.has(prevState) && !BUSY.has(f.reaction)) setBot(id, { lastAt: p.at || Date.now() });
}

function approvalLine(a) {
  const asked = toMs(a.asked_at), left = a.timeout_s ? Math.max(0, Math.round(a.timeout_s - (asked ? (Date.now() - asked) / 1000 : 0))) : 0;
  return { t: "approval", bot: a.profile, id: a.id, command: a.command || "", description: a.description || "",
           choices: a.choices || [], answerable: a.answerable_with || ["once", "deny"], timeout: left,
           origin: a.origin || null, state: a.state, session: a.session_id || "" };
}
function onApproval(a) {
  const live = a.state === "pending" || a.state === "answering";
  if (live) { pending.set(a.id, a.state); out(approvalLine(a)); }
  else { pending.delete(a.id); out({ t: "settled", bot: a.profile, id: a.id, by: a.answered_by?.surface || a.state }); }
}

function msgLine(bot, m) {
  return { t: "msg", bot, id: m.id, who: m.role === "user" ? "you" : bot, text: m.text || "", done: m.state !== "streaming", at: m.at || 0 };
}
function onMessage(c) {
  const bot = c.profile, m = c.message; if (!bot || !m || !bots.has(bot)) return;
  out(msgLine(bot, m));
  if (m.state !== "streaming" && m.text) setBot(bot, { last: (m.role === "user" ? "You: " : "") + firstLine(m.text), lastAt: m.at || Date.now() });
}

function onNotification(n) {
  if (n.kind === "approval") return;                       // the approval card comes from approvals.changed
  if (!n.body && n.source === "room") {
    // boopis 0.1.9 sends a room turn's end with no body and no room (B22): give the room a moment to be
    // re-read (groups.changed), then show the bot's newest room message
    const b = bots.get(n.profile), since = b?.lastAt || 0;
    setTimeout(() => { const x = bots.get(n.profile); if (x && x.lastAt > since - 120000) notify(n, x.last); }, 2500);
    return;
  }
  // a cron run or another program's turn also ends with no body: say what it was about
  notify(n, n.body || bots.get(n.profile)?.task || "");
}
function notify(n, body) {
  const b = bots.get(n.profile);
  out({ t: "notify", bot: n.profile, kind: n.kind, title: n.title || (b ? b.name : n.profile), body: body || "", at: n.at || Date.now(),
        room: n.room_id || "", session: n.session_id || "", source: n.source || "", urgent: !!n.urgent });
  if (b && n.body) setBot(n.profile, { last: firstLine(n.body), lastAt: n.at || Date.now() });
}

// boopis's "ink" colour (#1d1d1f, the main bot's) is drawn white on a dark theme, as the app does:
// any near-black bot colour becomes the island's white (the orb's eyes stay dark)
function onDark(c) {
  const m = /^#?([0-9a-f]{6})$/i.exec(String(c).trim());
  if (!m) return c;
  const n = parseInt(m[1], 16), r = (n >> 16) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
  return 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.16 ? "#f4f4f6" : "#" + m[1];
}

// ---- snapshots ------------------------------------------------------------------------------------
let lastEventId = 0;
async function roster() {
  const r = await get("/v1/bots");
  const prev = new Map(bots);
  bots.clear();
  for (const x of r.bots || []) {
    if (hidden(x.name)) continue;
    const old = prev.get(x.name);
    const row = { id: x.name, name: x.display_name || x.name, role: x.role || "", model: x.model || "", provider: x.provider || "",
                  shape: x.look?.shape || "circle", color: onDark(x.look?.color || "#a6a6ab"),
                  reaction: "idle", word: "", attention: false, activity: "", source: "", session: "", since: 0, summary: old?.summary || "",
                  last: old?.last || "", lastAt: old?.lastAt || 0 };
    if (x.presence) Object.assign(row, presenceFields(x.presence, old));
    if (old && old.since && BUSY.has(row.reaction)) row.since = old.since;
    bots.set(x.name, row);
  }
  lastEventId = Math.max(lastEventId, r.last_event_id || 0);
  out({ t: "bots", bots: [...bots.values()] });
  for (const b of bots.values()) if (BUSY.has(b.reaction)) summarize(b.id);
}
async function approvals() {
  const r = await get("/v1/approvals");
  const now = new Set();
  for (const a of r.approvals || []) { now.add(a.id); onApproval(a); }
  for (const [id] of pending) if (!now.has(id)) { pending.delete(id); out({ t: "settled", bot: "", id, by: "gone" }); }
}
async function readConversation(bot) {
  const at = sid => get("/v1/bots/" + enc(bot) + "/conversation?session=" + enc(sid) + "&limit=60");
  if (threadOf[bot]) {
    try { return await at(threadOf[bot]); } catch (e) { if (e.code !== "no_such_session" && e.code !== "bad_session") throw e; forget(bot); }
  }
  return at("latest");
}
async function say(bot, text) {
  const go = session => post("/v1/bots/" + enc(bot) + "/say", { text, session });
  let r;
  try { r = await go(threadOf[bot] || "latest"); }
  catch (e) { if (!threadOf[bot] || (e.code !== "no_such_session" && e.code !== "bad_session")) throw e; forget(bot); r = await go("latest"); }
  remember(bot, r?.said?.session_id);
}
async function thread(bot) {
  try {
    const r = await readConversation(bot);
    const messages = (r.messages || []).map(m => { const l = msgLine(bot, m); delete l.t; delete l.bot; return l; });
    out({ t: "thread", bot, session: r.session_id || "", messages });
    const last = r.messages && r.messages[r.messages.length - 1];
    const b = bots.get(bot);
    if (last && last.text && b && (last.at || 0) >= (b.lastAt || 0))
      setBot(bot, { last: (last.role === "user" ? "You: " : "") + firstLine(last.text), lastAt: last.at || b.lastAt });
  } catch (e) {
    if (e.code === "no_conversation") out({ t: "thread", bot, session: "", messages: [] });
    else throw e;
  }
}
async function rooms() {
  const r = await get("/v1/rooms");
  roomNames = Object.fromEntries((r.rooms || []).map(x => [x.id, x.name]));
  out({ t: "rooms", rooms: (r.rooms || []).map(x => ({ id: x.id, name: x.name, members: x.members || [] })) });
}
// a room's tail from the gateway (the local API lists rooms but carries no room log). Room events are
// {seq, kind: "message.user" | "message.member" | ..., payload: {text, member_id}, created_at}
async function roomTail(room) {
  const l = await userLink();
  const st = await l.call("groups.state", { room_id: room });
  const latest = st?.room?.latest_seq || 0;
  const r = await l.call("groups.log", { room_id: room, since_seq: Math.max(0, latest - 200), limit: 200 });
  const events = (r.events || []).filter(e => { const k = e.kind || e.type; return k === "message.user" || k === "message.member"; })
    .map(e => ({ seq: e.seq, who: (e.kind || e.type) === "message.user" ? "you" : String(e.payload?.member_id ?? e.actor?.profile ?? ""),
                 text: e.payload?.text ?? "", at: toMs(e.created_at) }));
  return { events, driver: st?.driver_status || null };
}
// last activity: a bot's newest room message counts (named bots have no last_session in the roster)
function lastFromRoom(room, events) {
  const name = roomNames[room] || room;
  for (let i = events.length - 1; i >= 0; i--) {
    const e = events[i], b = bots.get(e.who);
    if (!b || !e.at || e.at <= (b.lastAt || 0)) continue;
    setBot(e.who, { last: name + ": " + firstLine(e.text), lastAt: e.at });
  }
}
const roomTimers = {};
function roomSoon(room) {           // groups.changed comes in bursts: read the room once per burst
  clearTimeout(roomTimers[room]);
  roomTimers[room] = setTimeout(() => roomLog(room).catch(() => {}), 400);
}
async function roomLog(room, emit = room === openRoom) {
  const { events, driver: d } = await roomTail(room);
  lastFromRoom(room, events);
  roomPings(room, events);
  if (!emit) return;
  out({ t: "roomlog", room, events });
  const act = (d?.member_activity || []).filter(a => a.status === "running");
  out({ t: "roomstate", room, working: d && d.working ? act.map(a => a.member_id) : [],
        round: act.length ? (act[0].round_index || 0) + 1 : 0, waiting: !!(d && d.blocked) });
}
async function snapshot() {
  await roster();
  await Promise.all([approvals(), rooms().catch(() => out({ t: "rooms", rooms: [] }))]);
  for (const id of bots.keys()) await thread(id).catch(() => {});
  for (const room of Object.keys(roomNames)) await roomLog(room).catch(() => {});
}

// ---- the event stream -----------------------------------------------------------------------------
let stream = null;
function follow() {
  return new Promise(resolve => {
    const headers = { Authorization: "Bearer " + api.token, Accept: "text/event-stream" };
    if (lastEventId) headers["Last-Event-ID"] = String(lastEventId);
    const req = request({ host: api.host, port: api.port, method: "GET", path: "/v1/events?conversations=1", headers }, res => {
      if (res.statusCode !== 200) { res.resume(); res.on("end", () => resolve("http_" + res.statusCode)); return; }
      res.setEncoding("utf8");
      let buf = "", ev = { event: "", data: "", id: "" };
      res.on("data", chunk => {
        buf += chunk;
        let nl;
        while ((nl = buf.indexOf("\n")) >= 0) {
          const line = buf.slice(0, nl).replace(/\r$/, ""); buf = buf.slice(nl + 1);
          if (line === "") { dispatch(ev); ev = { event: "", data: "", id: "" }; continue; }
          if (line.startsWith(":")) continue;
          const c = line.indexOf(":"), k = c < 0 ? line : line.slice(0, c), v = c < 0 ? "" : line.slice(c + 1).replace(/^ /, "");
          if (k === "data") ev.data += (ev.data ? "\n" : "") + v; else if (k === "event") ev.event = v; else if (k === "id") ev.id = v;
        }
      });
      res.on("end", () => resolve("ended"));
      res.on("error", () => resolve("ended"));
    });
    req.on("error", e => resolve(e.code || "error"));
    req.end();
    stream = req;
  });
}
function dispatch(ev) {
  if (!ev.data) return;
  let d; try { d = JSON.parse(ev.data); } catch { return; }
  if (ev.id) lastEventId = Math.max(lastEventId, Number(ev.id) || 0);
  const type = d.type || ev.event, x = d.data;
  switch (type) {
    case "bots.presence": onPresence(x); break;
    case "bots.changed": roster().catch(() => {}); break;
    case "conversation.message": onMessage(x); break;
    case "notifications.new": onNotification(x); break;
    case "approvals.changed": onApproval(x); break;
    case "lagged": snapshot().catch(() => {}); break;
    default: if (ev.event === "lagged") snapshot().catch(() => {});
  }
}

// ---- start ----------------------------------------------------------------------------------------
let retryMs = 5000, retryTimer = null;
function scheduleStart(ms) {
  clearTimeout(retryTimer);
  retryTimer = setTimeout(start, ms);
}
function nextBackoff() {
  const d = retryMs;
  retryMs = Math.min(Math.round(retryMs * 1.5), 15000);
  return d;
}
async function gatewayUp() { try { const id = await control(ROOT, { verb: "identify" }); return id.state === "ready"; } catch { return false; } }
async function start() {
  if (!existsSync(DATA) || !existsSync(ROOT)) { out({ t: "link", up: false, why: "nohome" }); return scheduleStart(nextBackoff()); }
  try { api = readApi(); } catch (e) {
    api = null;
    out({ t: "link", up: false, why: (await gatewayUp()) ? "off" : "closed", detail: e.code === "token_mode" ? e.message : "no local API" });
    return scheduleStart(nextBackoff());
  }
  try {
    await get("/v1");
  } catch (e) {
    const off = e.status === 401 || e.status === 403;
    out({ t: "link", up: false, why: off ? "error" : (await gatewayUp()) ? "off" : "closed", detail: e.code });
    return scheduleStart(off ? 3000 : nextBackoff());
  }
  retryMs = 5000;
  out({ t: "link", up: true });
  try { await snapshot(); } catch (e) { out({ t: "link", up: false, why: "error", detail: e.code || String(e.message || e) }); return scheduleStart(nextBackoff()); }
  const why = await follow();          // stays here while the stream is open
  stream = null;
  out({ t: "link", up: false, why: "closed", detail: why });
  scheduleStart(2000);                 // re-read the address and token (a boopis restart or Rotate makes new ones)
}

const ERRWORDS = { policy_refused: "Only Allow once or Deny can be answered from the island; grant the rest in boopis." };
createInterface({ input: process.stdin }).on("line", async line => {
  let c; try { c = JSON.parse(line); } catch { return; }
  try {
    if (c.cmd === "send") await say(c.bot, String(c.text || ""));
    else if (c.cmd === "approve") {
      const r = await post("/v1/approvals/" + enc(c.id), { choice: c.choice });
      if (r.approval) onApproval(r.approval);
    }
    else if (c.cmd === "interrupt") {
      const b = bots.get(c.bot);
      if (!b || !BUSY.has(b.reaction)) throw new ApiError(0, "not_busy", (b ? b.name : c.bot) + " isn't doing anything to stop.");
      const l = await botLink(c.bot);
      const r = await l.call("session.active_list", {});
      const rows = (r.sessions || []).filter(s => s.status !== "idle" && (!b.session || s.id === b.session || s.session_key === b.session));
      if (!rows.length) throw new ApiError(0, "no_session", "boopis has no running turn of " + b.name + " to stop.");
      for (const s of rows) await l.call("session.interrupt", { session_id: s.id });
    }
    else if (c.cmd === "thread") await thread(c.bot);
    else if (c.cmd === "room") { openRoom = c.room; await roomLog(c.room); }
    else if (c.cmd === "roomSend") await post("/v1/rooms/" + enc(c.room) + "/say", { text: String(c.text || "") });
    else if (c.cmd === "refresh") { if (!stream) { retryMs = 5000; scheduleStart(0); } else await snapshot(); }
    else if (c.cmd === "seen") {
      if (lastSeq[c.room] && lastSeq[c.room] > (seenOf[c.room] || 0)) { seenOf[c.room] = lastSeq[c.room]; saveSeen(); }
      out({ t: "roomping", room: c.room, unseen: 0, last: null, seen: seenOf[c.room] || 0 });
    }
  } catch (e) {
    out({ t: "error", cmd: c.cmd, bot: c.bot || "", code: e.code || "", detail: ERRWORDS[e.code] || String(e.message || e) });
  }
}).on("close", () => process.exit(0));

start();
