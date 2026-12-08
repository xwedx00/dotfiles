.pragma library

// Pure helpers for the x00 notification center. Everything that reads text
// from notifications treats it as untrusted: it is shown as plain text only,
// trimmed to a sane length, and never put into a shell command.

var MAX_TEXT = 600
var MAX_SAVED = 200
var MAX_SNOOZED = 100

function clean(value, limit) {
  var text = String(value === undefined || value === null ? "" : value)
  // Notification bodies may carry markup; the center shows plain text only.
  text = text.replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&")
  text = text.replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "").trim()
  var max = limit || MAX_TEXT
  return text.length > max ? text.slice(0, max - 1) + "…" : text
}

// One display row from a stored entry (the daemon's history row, or a saved
// or snoozed copy of one).
function row(entry) {
  if (!entry || typeof entry !== "object") return null
  var key = clean(entry.key, 64)
  if (!key) return null
  var app = clean(entry.app || entry.source || "", 80)
  var ts = Number(entry.ts) || Number(entry.closed_ts) || 0
  return {
    key: key,
    app: app || "System",
    appIcon: clean(entry.appIcon, 200),
    glyph: clean(entry.glyph, 8),
    summary: clean(entry.summary, 200),
    body: clean(entry.body || entry.rawBody, MAX_TEXT),
    urgency: Math.max(0, Math.min(2, isFinite(Number(entry.urgency)) && entry.urgency !== null && entry.urgency !== "" ? Number(entry.urgency) : 1)),
    ts: ts,
    closedTs: Number(entry.closed_ts) || ts,
    savedTs: Number(entry.saved_ts) || 0,
    until: Number(entry.until) || 0,
    entry: entry
  }
}

function rows(entries) {
  var out = []
  if (!Array.isArray(entries)) return out
  for (var i = 0; i < entries.length; i++) {
    var r = row(entries[i])
    if (r) out.push(r)
  }
  return out
}

function parseJson(text, fallback) {
  try {
    var value = JSON.parse(String(text || ""))
    return value === null || value === undefined ? fallback : value
  } catch (e) {
    return fallback
  }
}

function parseState(text) {
  var raw = parseJson(text, {})
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) raw = {}
  return {
    lastSeen: Number(raw.lastSeen) || 0,
    saved: Array.isArray(raw.saved) ? raw.saved.slice(0, MAX_SAVED) : [],
    snoozed: Array.isArray(raw.snoozed) ? raw.snoozed.slice(0, MAX_SNOOZED) : [],
    collapsed: raw.collapsed && typeof raw.collapsed === "object" ? raw.collapsed : {}
  }
}

function serialiseState(state) {
  return JSON.stringify({
    lastSeen: state.lastSeen || 0,
    saved: (state.saved || []).slice(0, MAX_SAVED),
    snoozed: (state.snoozed || []).slice(0, MAX_SNOOZED),
    collapsed: state.collapsed || {}
  }) + "\n"
}

function matches(r, query) {
  var q = String(query || "").trim().toLowerCase()
  if (!q) return true
  return (r.app + " " + r.summary + " " + r.body).toLowerCase().indexOf(q) !== -1
}

// Rows grouped by app, newest group first, each group newest first.
function groups(list, query) {
  var byApp = {}, order = []
  for (var i = 0; i < list.length; i++) {
    var r = list[i]
    if (!matches(r, query)) continue
    if (!byApp[r.app]) { byApp[r.app] = []; order.push(r.app) }
    byApp[r.app].push(r)
  }
  var out = order.map(function(app) {
    var items = byApp[app].sort(function(a, b) { return b.ts - a.ts })
    return { app: app, items: items, newest: items[0].ts, urgent: items.some(function(r) { return r.urgency >= 2 }) }
  })
  out.sort(function(a, b) { return b.newest - a.newest })
  return out
}

function unread(list, lastSeen) {
  var n = 0
  for (var i = 0; i < list.length; i++) if (list[i].closedTs > lastSeen) n++
  return n
}

// "now", "4m", "2h", "yesterday", or a date.
function ago(ts, now, locale) {
  var s = Math.max(0, Math.round(now - ts))
  if (s < 45) return { key: "time.now", n: 0 }
  if (s < 3600) return { key: "time.minutes", n: Math.round(s / 60) }
  if (s < 86400) return { key: "time.hours", n: Math.round(s / 3600) }
  if (s < 172800) return { key: "time.yesterday", n: 0 }
  return { key: "time.days", n: Math.floor(s / 86400) }
}

// When a snooze choice ends, in seconds since the epoch.
function snoozeUntil(choice, nowMs) {
  var now = new Date(nowMs)
  switch (choice) {
  case "15m": return nowMs / 1000 + 15 * 60
  case "1h": return nowMs / 1000 + 3600
  case "3h": return nowMs / 1000 + 3 * 3600
  case "tonight": {
    var t = new Date(now); t.setHours(19, 0, 0, 0)
    if (t.getTime() <= nowMs) t.setDate(t.getDate() + 1)
    return t.getTime() / 1000
  }
  case "tomorrow": {
    var m = new Date(now); m.setDate(m.getDate() + 1); m.setHours(9, 0, 0, 0)
    return m.getTime() / 1000
  }
  }
  return nowMs / 1000 + 3600
}

function urgencyName(u) {
  return u >= 2 ? "critical" : (u <= 0 ? "low" : "normal")
}

// The open window an app's notification most likely came from.
function windowFor(app, clients) {
  var a = String(app || "").toLowerCase().replace(/[^a-z0-9]/g, "")
  if (!a || !Array.isArray(clients)) return null
  var best = null
  for (var i = 0; i < clients.length; i++) {
    var c = clients[i]
    var cls = String(c["class"] || c.initialClass || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    if (!cls) continue
    if (cls === a || cls.indexOf(a) !== -1 || a.indexOf(cls) !== -1) {
      if (!best || (c.focusHistoryID || 0) < (best.focusHistoryID || 0)) best = c
    }
  }
  return best && /^0x[0-9a-f]+$/i.test(String(best.address)) ? best : null
}
