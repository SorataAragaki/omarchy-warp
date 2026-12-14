// Pure parsing helpers for warp-cli JSON output.
//
// This file is intentionally plain ECMAScript so it can be consumed two ways:
//   - QML:     import "warp-parse.js" as WarpParse
//   - Node:    require('./warp-parse.js')  (used by tests/)
//
// Keeping the parsing logic in one shared file means the unit tests exercise
// exactly the code the widget runs.

// --- status ---------------------------------------------------------------
// `warp-cli -j status` returns a flat object whose `reason` is a serde-tagged
// enum: unit variants are plain strings ("Manual", "NetworkHealthy",
// "NetworkDegraded") while data-carrying variants are objects
// (e.g. {"NetworkDegraded": {"rtt_ms": 187, "loss_percent": 0.01}}).
// Both shapes must be understood.
function parseStatus(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || "{}"))
  } catch (e) {
    return { ok: false, connState: "error", degraded: false, rttMs: -1 }
  }

  var status = String(doc.status || "").toLowerCase()
  var connState
  if (status.indexOf("reconnect") === 0 || status === "connecting") connState = "connecting"
  else if (status.indexOf("disconnect") === 0) connState = status === "disconnecting" ? "disconnecting" : "disconnected"
  else if (status === "connected") connState = "connected"
  else if (status === "disconnected") connState = "disconnected"
  else connState = "unknown"

  var reason = doc.reason
  var degraded = false
  if (typeof reason === "string") {
    // Unit-variant form, e.g. "NetworkDegraded".
    degraded = reason === "NetworkDegraded"
  } else if (reason && typeof reason === "object") {
    // Struct-variant form, e.g. {"NetworkDegraded": {...}}.
    degraded = !!reason.NetworkDegraded
  }

  var rttMs = -1
  if (degraded && reason && typeof reason === "object" && reason.NetworkDegraded) {
    var info = reason.NetworkDegraded
    if (typeof info.rtt_ms === "number") rttMs = Math.round(info.rtt_ms)
  }

  return { ok: true, connState: connState, degraded: degraded, rttMs: rttMs }
}

// --- settings -------------------------------------------------------------
function parseSettings(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || "{}"))
  } catch (e) {
    return null
  }
  var settings = doc.settings || {}
  return {
    operationMode: String(settings.operation_mode || ""),
    // `proxy_port` is only present while operation_mode === "proxy".
    proxyPort: Number(settings.proxy_port || 0)
  }
}

// --- registration ---------------------------------------------------------
function parseRegistration(raw) {
  if (String(raw || "").trim() === "") return null
  var doc
  try {
    doc = JSON.parse(String(raw))
  } catch (e) {
    return null
  }
  var account = doc.account || {}
  return {
    accountType: String(account.type || ""),
    accountId: String(account.id || ""),
    managed: doc.managed === true
  }
}

// --- tunnel stats ---------------------------------------------------------
function parseTunnelStats(raw) {
  if (String(raw || "").trim() === "") return null
  var doc
  try {
    doc = JSON.parse(String(raw))
  } catch (e) {
    return null
  }
  // While disconnected the daemon answers with an error object instead of stats.
  if (doc.code || doc.error) return null

  var edge = doc.edge || {}
  var endpoint = ""
  if (doc.v4_endpoint && doc.v4_endpoint !== "0.0.0.0") endpoint = String(doc.v4_endpoint)
  else if (doc.v6_endpoint) endpoint = String(doc.v6_endpoint)

  return {
    exitColo: String(edge.colo || ""),
    latencyMs: typeof doc.estimated_latency_ms === "number" ? Math.round(doc.estimated_latency_ms) : -1,
    loss: typeof doc.estimated_loss === "number" ? doc.estimated_loss : -1,
    protocol: String(doc.protocol || ""),
    endpoint: endpoint
  }
}

// Detect the daemon's "terms not accepted" response. The widget never passes
// --accept-tos, so this lets it surface a setup hint instead of raw stderr.
function isTosError(raw) {
  return String(raw || "").toLowerCase().indexOf("terms of service") !== -1
}

// CommonJS export for Node tests. In QML `module` is undefined and this block
// is skipped, while the top-level functions are exposed via the import alias.
if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parseStatus: parseStatus,
    parseSettings: parseSettings,
    parseRegistration: parseRegistration,
    parseTunnelStats: parseTunnelStats,
    isTosError: isTosError
  }
}
