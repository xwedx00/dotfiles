// Pure helpers for the Spotify bar widget. No QML types in here, so the logic
// can be checked with plain node.

// The Spotify desktop client registers as org.mpris.MediaPlayer2.spotify.
function isSpotify(player) {
  if (!player) return false
  var dbus = String(player.dbusName || "").toLowerCase()
  var entry = String(player.desktopEntry || "").toLowerCase()
  var identity = String(player.identity || "").toLowerCase()
  return dbus.indexOf("org.mpris.mediaplayer2.spotify") === 0 || entry === "spotify" || identity === "spotify"
}

function findSpotify(players) {
  var list = players || []
  for (var i = 0; i < list.length; i++) {
    if (isSpotify(list[i])) return list[i]
  }
  return null
}

// Repeat cycles the way Spotify's own button does: off -> all -> one -> off.
// States are the MprisLoopState enum names: "None", "Playlist", "Track".
function nextLoopName(current) {
  if (current === "None") return "Playlist"
  if (current === "Playlist") return "Track"
  return "None"
}

function formatTime(seconds) {
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  var r = s % 60
  var mm = h > 0 && m < 10 ? "0" + m : String(m)
  return (h > 0 ? h + ":" : "") + mm + ":" + (r < 10 ? "0" + r : r)
}

if (typeof module !== "undefined") {
  module.exports = {
    isSpotify: isSpotify,
    findSpotify: findSpotify,
    nextLoopName: nextLoopName,
    formatTime: formatTime
  }
}
