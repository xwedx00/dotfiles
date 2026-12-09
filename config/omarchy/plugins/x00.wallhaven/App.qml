import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// x00 Wallhaven: everything about x00-wall in one window.
//
//   Now      the wallpaper on screen: its creator and tags (block, favourite,
//            block the keyword), heart, dislike, new SFW / NSFW
//   Dry run  a pick that changes nothing, with every decision: route
//            (favourite or top list, and why), query, pages, checks, result
//   History  every wallhaven wallpaper set (logged), then earlier ones (the
//            never-repeat list); use again, heart, dislike, open
//   Hearted  ~/Pictures/Wallhaven/Favorites
//   Taste    blocked tags, keywords and creators; favourite tags; followed
//            creators; add keywords and creators by name
//   Balance  how often favourites lead, a simulator, and the numbers
//
// Open: omarchy-shell shell summon x00.wallhaven '{}' (the app launcher entry
// "Wallhaven" does this). All work goes through x00-wall and x00-wall-tags;
// commands are argument lists, wallhaven text is drawn as plain text.
Item {
  id: root

  // ---- plugin lifecycle (same contract as omarchy.dev-gallery) -------------
  property var shell: null
  property bool closingFromHost: false

  function open(payloadJson) {
    closingFromHost = false
    window.visible = true
    // Payload: {"page": "dry"|"history"|…, "run": true (start a dry run),
    //           "mode": "sfw"|"sketchy"|"nsfw", "words": "…"}
    var p = json(payloadJson || "{}", {}) || {}
    if (typeof p.page === "string" && pages.indexOf(p.page) !== -1) currentPage = p.page
    if (p.mode === "sfw" || p.mode === "sketchy" || p.mode === "nsfw") dryMode = p.mode
    refreshAll()
    if (p.run === true) { currentPage = "dry"; dryRun(typeof p.words === "string" ? p.words : "") }
    Qt.callLater(function() { keys.forceActiveFocus() })
  }
  function close() {
    closingFromHost = true
    window.visible = false
    closingFromHost = false
  }
  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide("x00.wallhaven")
    else window.visible = false
  }

  // ---- theme ---------------------------------------------------------------
  readonly property color fg: Commons.Color.foreground
  readonly property color bg: Commons.Color.background
  readonly property color accent: Commons.Color.accent
  readonly property color urgent: Commons.Color.urgent
  readonly property string font: Style.font.family
  function tint(a) { return Qt.rgba(fg.r, fg.g, fg.b, a) }

  // ---- paths ---------------------------------------------------------------
  readonly property string home: Quickshell.env("HOME")
  readonly property string bin: home + "/.local/bin/"
  readonly property string tagsCmd: bin + "x00-wall-tags"
  readonly property string wallCmd: bin + "x00-wall"
  readonly property string favCmd: bin + "x00-wall-fav"
  readonly property string currentLink: home + "/.local/state/omarchy/current/background"
  readonly property string tracePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/x00-wallhaven-trace.jsonl"

  // ---- state ---------------------------------------------------------------
  readonly property var pages: ["now", "dry", "history", "hearted", "taste", "balance"]
  readonly property var pageNames: ({ now: "Now", dry: "Dry run", history: "History", hearted: "Hearted", taste: "Taste", balance: "Balance" })
  readonly property var pageIcons: ({ now: "\u{F02E9}", dry: "\u{F0668}", history: "\u{F02DA}", hearted: "\u{F02D1}", taste: "\u{F068B}", balance: "\u{F05D1}" })
  property string currentPage: "now"

  property string currentFile: ""
  property var currentInfo: ({ id: null, tags: [] })
  property bool currentHearted: false
  property var prefs: null
  property var stats: null
  property var history: []
  property var hearted: []
  property var sim: null
  property string status: ""
  property bool busy: false            // a real wallpaper change is running

  // Dry run
  property string dryMode: "sfw"
  property var trace: []
  property bool dryRunning: false
  property string dryError: ""
  readonly property var dryPick: { for (var i = trace.length - 1; i >= 0; i--) if (trace[i].step === "pick") return trace[i]; return null }

  // History / Hearted selection
  property string historyFilter: "all"
  readonly property var historyShown: history.filter(function(h) {
    return historyFilter === "all" || (historyFilter === "set" && h.how !== "earlier")
      || (historyFilter === "hearted" && h.hearted) || (historyFilter === "disliked" && h.disliked)
  })
  property var selected: null          // { id, file?, thumb?, page? }
  property var selectedInfo: ({ id: null, tags: [] })

  function say(text) { status = text; statusTimer.restart() }
  Timer { id: statusTimer; interval: 4200; onTriggered: root.status = "" }

  // ---- commands ------------------------------------------------------------
  // run(argv, cb(stdout, code)): one Process per call, argument lists only.
  Component {
    id: jobComponent
    Process {
      id: job
      property var cb: null
      property string out: ""
      property bool streamDone: false
      property int code: -1
      function finish() { if (streamDone && code !== -1) { if (cb) cb(out, code); job.destroy() } }
      stdout: StdioCollector { onStreamFinished: { job.out = text; job.streamDone = true; job.finish() } }
      onExited: function(exitCode) { job.code = exitCode; job.finish() }
    }
  }
  function run(argv, cb) {
    var j = jobComponent.createObject(root, { command: argv, cb: cb || null })
    j.running = true
  }
  function json(text, fallback) { try { return JSON.parse(String(text)) } catch (e) { return fallback } }

  function refreshAll() {
    refreshCurrent()
    refreshPrefs()
    refreshStats()
    refreshHistory()
    refreshHearted()
  }
  function refreshCurrent() {
    run(["readlink", "-f", currentLink], function(out) {
      root.currentFile = String(out).trim()
      run([tagsCmd, "show", root.currentFile], function(o) { root.currentInfo = json(o, { id: null, tags: [] }) })
      run([favCmd, "status", root.currentFile], function(o) { root.currentHearted = String(o).trim() !== "" })
    })
  }
  function refreshPrefs() { run([tagsCmd, "prefs"], function(o) { root.prefs = json(o, null) }) }
  function refreshStats() { run([tagsCmd, "stats"], function(o) { root.stats = json(o, null) }) }
  function refreshHistory() { run([tagsCmd, "history"], function(o) { root.history = json(o, []) }) }
  function refreshHearted() { run([tagsCmd, "favs"], function(o) { root.hearted = json(o, []) }) }
  function refreshSelected() {
    if (!selected || !selected.id) { selectedInfo = ({ id: null, tags: [] }); return }
    var want = selected.id
    run([tagsCmd, "show", want], function(o) { if (root.selected && root.selected.id === want) root.selectedInfo = json(o, { id: null, tags: [] }) })
  }
  function select(item) { selected = item; selectedInfo = ({ id: item ? item.id : null, tags: [] }); refreshSelected() }

  // A change to your taste, then everything that shows it.
  function edit(argv, said) {
    run([tagsCmd].concat(argv), function(o, code) {
      root.say(code === 0 ? said : "Couldn't change that")
      root.refreshPrefs(); root.refreshStats()
      run([tagsCmd, "show", root.currentFile], function(o2) { root.currentInfo = json(o2, root.currentInfo) })
      root.refreshSelected()
    })
  }
  function tagAction(tag, button, modifiers) {
    var id = String(tag.id), name = String(tag.name)
    if (tag.state === "word") return edit(["word", "clear", tag.word], "Keyword unblocked: " + tag.word)
    if (button === Qt.MiddleButton || (button === Qt.LeftButton && (modifiers & Qt.ShiftModifier)))
      return edit(["tag", "word", id, name], "Keyword blocked from " + name)
    if (button === Qt.RightButton)
      return edit(["tag", tag.state === "liked" ? "clear" : "like", id, name], (tag.state === "liked" ? "Not a favourite: " : "Favourite: ") + name)
    return edit(["tag", tag.state === "blocked" ? "clear" : "block", id, name], (tag.state === "blocked" ? "Unblocked: " : "Blocked: ") + name)
  }
  function userAction(user, button) {
    var n = String(user.name)
    if (button === Qt.RightButton)
      return edit(["user", user.state === "liked" ? "clear" : "like", n], (user.state === "liked" ? "Unfollowed: " : "Following: ") + n)
    return edit(["user", user.state === "blocked" ? "clear" : "block", n], (user.state === "blocked" ? "Unblocked creator: " : "Blocked creator: ") + n)
  }

  // Real changes: x00-wall runs on its own (it themes the whole desktop).
  function setWallpaper(argv, said) {
    if (busy) return
    busy = true
    say(said)
    run([wallCmd].concat(argv), function(o, code) {
      root.busy = false
      root.say(code === 0 ? "Done" : "That didn't work (see the notification)")
      root.refreshAll()
    })
  }
  function dislike(target) {
    run([tagsCmd, "dislike", target], function(o, code) {
      var r = String(o).trim()
      root.say(r === "replacing" ? "Disliked: a new wallpaper is on its way" : (code === 0 ? "Disliked: it won't come back" : "Only wallhaven wallpapers can be disliked"))
      if (r === "replacing") { root.busy = true; replaceWatch.restart() }
      root.refreshHistory(); root.refreshHearted(); root.refreshStats()
    })
  }
  Timer { id: replaceWatch; interval: 9000; onTriggered: { root.busy = false; root.refreshAll() } }
  function toggleHeart(file) {
    if (!file) return
    run([favCmd, "toggle", file], function(o) {
      var r = String(o).trim()
      root.say(r === "added" ? "Hearted" : (r === "removed" ? "Unhearted" : "Couldn't heart that"))
      root.refreshCurrent(); root.refreshHearted(); root.refreshHistory(); root.refreshStats()
    })
  }
  function openPage(id) { if (/^[a-z0-9]+$/.test(String(id))) run(["xdg-open", "https://wallhaven.cc/w/" + id]) }

  function dryRun(words) {
    if (dryRunning) return
    dryRunning = true
    dryError = ""
    trace = []
    var argv = ["sh", "-c", 'f=$1; shift; : >"$f"; X00_WALL_DRY=1 X00_WALL_TRACE="$f" exec "$0" "$@" 2>&1', wallCmd, tracePath, dryMode]
    var w = String(words || "").trim()
    if (w !== "") argv = argv.concat(w.split(/\s+/))
    run(argv, function(out, code) {
      run(["cat", root.tracePath], function(t) {
        root.trace = String(t).split("\n").filter(function(l) { return l.trim() !== "" }).map(function(l) { return json(l, null) }).filter(function(x) { return x })
        root.dryRunning = false
        if (code !== 0) root.dryError = String(out).split("\n").filter(function(l) { return l.indexOf("x00-wall:") === 0 }).join("\n") || "The dry run failed"
      })
    })
  }

  // Human words for a trace step.
  function stepTitle(s) {
    switch (s.step) {
    case "start": return "Start"
    case "route": return s.route === "favourite" ? "Route: favourite" : "Route: top list"
    case "hearts": return "Favourite: like a hearted wallpaper"
    case "search": return "Search"
    case "page": return "Page " + s.page
    case "check": return (s.ok ? "✓ " : "✕ ") + s.id
    case "fallback": return "Fallback"
    case "pick": return "Picked " + s.id
    }
    return s.step
  }
  function stepText(s) {
    switch (s.step) {
    case "start":
      return s.mode.toUpperCase() + " (purity " + s.purity + ", categories " + s.categories + ")"
        + (s.words ? "  ·  words: " + s.words : "")
        + "  ·  " + (s.excludes ? "excluded in the search: " + s.excludes : "nothing blocked in the search")
        + "  ·  " + (s.checks ? "each candidate's tags and creator get checked" : "no per-pick checks (nothing blocked)")
    case "route":
      return s.why + (s.favourites && s.favourites.length ? "  ·  turn order: " + s.favourites.map(function(f) { return f.name }).join(", ") : "")
    case "hearts": return "seed wallpaper " + (s.seed || "none")
    case "search":
      return "q = “" + (s.q || "") + "”  ·  " + s.args + "  ·  " + s.total + " wallpapers on " + s.last_page + " pages (24 a page)"
    case "page": return s.results + " results, " + s.unseen + " not shown before and small enough for Aether"
    case "check": return s.why + (s.uploader ? "  ·  by " + s.uploader : "") + (s.tags !== undefined ? "  ·  " + s.tags + " tags" : "")
    case "fallback": return s.reason + ": the normal top-list pick takes over"
    case "pick": return "page " + s.page + " of " + s.last_page + "  ·  " + s.how
    }
    return JSON.stringify(s)
  }

  function simulate(n) { run([tagsCmd, "simulate", String(n)], function(o) { root.sim = json(o, null) }) }
  function setShare(v) { edit(["share", String(Math.round(v))], "Favourites lead " + Math.round(v) + "% of normal picks") }

  // Chips for the taste lists.
  readonly property var tasteBlocked: {
    var p = prefs, out = []
    if (!p) return out
    ;(p.blockWords || []).forEach(function(w) { out.push({ kind: "word", name: w, label: w + "*", state: "word" }) })
    ;(p.blockUsers || []).forEach(function(u) { out.push({ kind: "user", name: u, label: "\u{F0004} " + u, state: "blocked" }) })
    ;(p.blockTags || []).forEach(function(t) { out.push({ kind: "tag", id: t.id, name: t.name, label: t.name, state: "blocked" }) })
    return out
  }
  readonly property var tasteLikedTags: prefs ? (prefs.likeTags || []).map(function(t) { return { kind: "tag", id: t.id, name: t.name, label: t.name, state: "liked" } }) : []
  readonly property var tasteFollowed: prefs ? (prefs.likeUsers || []).map(function(u) { return { kind: "user", name: u, label: "\u{F0004} " + u, state: "liked" } }) : []
  function removePref(c) {
    if (c.kind === "word") edit(["word", "clear", c.name], "Keyword unblocked: " + c.name)
    else if (c.kind === "user") edit(["user", "clear", c.name], "Removed " + c.name)
    else edit(["tag", "clear", String(c.id), c.name], "Removed " + c.name)
  }
  function chipsFor(info) {
    var out = []
    if (!info) return out
    if (info.uploader) out.push({ kind: "user", name: info.uploader.name, state: info.uploader.state || "", label: "\u{F0004} " + info.uploader.name })
    ;(info.tags || []).forEach(function(t) {
      out.push({ kind: "tag", id: t.id, name: t.name, state: t.state || "", word: t.word || "",
                 label: t.state === "word" ? t.name + "  (" + t.word + "*)" : t.name })
    })
    return out
  }

  function fmtDate(ts) {
    if (!ts) return "earlier"
    return new Date(ts * 1000).toLocaleString(Qt.locale(Commons.I18n.formatLocale), "d MMM, HH:mm")
  }

  // ---- the window ----------------------------------------------------------
  FloatingWindow {
    id: window
    title: "Wallhaven"
    color: root.bg
    implicitWidth: 1240
    implicitHeight: 820
    minimumSize: Qt.size(980, 640)

    onVisibleChanged: {
      if (!visible && !root.closingFromHost && root.shell && typeof root.shell.hide === "function")
        root.shell.hide("x00.wallhaven")
    }

    FocusScope {
      id: keys
      anchors.fill: parent
      focus: true
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) { root.requestClose(); event.accepted = true; return }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        var n = event.key - Qt.Key_1
        if (n >= 0 && n < root.pages.length) { root.currentPage = root.pages[n]; event.accepted = true }
        else if (event.key === Qt.Key_R) { root.refreshAll(); root.say("Refreshed"); event.accepted = true }
      }

      // ---------------- sidebar ----------------
      Rectangle {
        id: sidebar
        width: 220
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        color: root.tint(0.04)

        Column {
          anchors.fill: parent
          anchors.margins: 16
          spacing: 6

          T { text: "Wallhaven"; font.pixelSize: Style.font.title; font.bold: true }
          T {
            text: root.stats ? root.stats.seen + " seen  ·  " + root.stats.hearted + " hearted" : " "
            opacity: 0.6; font.pixelSize: Style.font.caption
          }
          Item { width: 1; height: 12 }

          Repeater {
            model: root.pages
            delegate: Rectangle {
              required property string modelData
              required property int index
              readonly property bool on: root.currentPage === modelData
              width: parent.width
              height: 38
              radius: 8
              color: on ? root.tint(0.12) : (navMouse.containsMouse ? root.tint(0.06) : "transparent")
              Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 12
                spacing: 10
                T { text: root.pageIcons[modelData]; width: 20; font.pixelSize: Style.font.subtitle }
                T { text: root.pageNames[modelData]; font.bold: parent.parent.on }
              }
              T { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: String(index + 1); opacity: 0.35; font.pixelSize: Style.font.caption }
              MouseArea { id: navMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.currentPage = modelData }
            }
          }
        }

        Column {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: 16
          spacing: 8
          T { text: root.busy ? "Changing the wallpaper…" : "New wallpaper"; opacity: 0.6; font.pixelSize: Style.font.caption }
          Row {
            spacing: 8
            Btn { text: "SFW"; iconText: "\u{F02E9}"; enabled: !root.busy; onClicked: root.setWallpaper(["sfw"], "Getting a new SFW wallpaper…") }
            Btn { text: "NSFW"; iconText: "\u{F02E9}"; enabled: !root.busy; onClicked: root.setWallpaper(["nsfw"], "Getting a new NSFW wallpaper…") }
          }
          T { width: parent.width; text: root.status; wrapMode: Text.Wrap; color: root.accent; font.pixelSize: Style.font.caption; visible: text !== "" }
          T { text: "1–6 pages  ·  R refresh  ·  Esc close"; opacity: 0.4; font.pixelSize: Style.font.caption }
        }
      }

      // ---------------- pages ----------------
      Item {
        id: content
        anchors.left: sidebar.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 22

        // ===== Now =====
        Item {
          anchors.fill: parent
          visible: root.currentPage === "now"

          Rectangle {
            id: nowImageBox
            width: parent.width * 0.58
            height: width * 9 / 16
            radius: 10
            color: root.tint(0.05)
            clip: true
            Image {
              anchors.fill: parent
              source: root.currentFile ? "file://" + root.currentFile : ""
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              sourceSize.width: 1200
            }
          }

          Column {
            anchors.left: nowImageBox.right
            anchors.leftMargin: 22
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 10

            T { text: "On screen"; opacity: 0.6; font.pixelSize: Style.font.caption }
            T { width: parent.width; text: root.currentInfo.id ? "wallhaven " + root.currentInfo.id : "Not a wallhaven wallpaper"; font.pixelSize: Style.font.title; font.bold: true; elide: Text.ElideRight }
            T { width: parent.width; text: root.currentFile.split("/").pop(); opacity: 0.5; font.pixelSize: Style.font.caption; elide: Text.ElideMiddle }
            Flow {
              width: parent.width
              spacing: 8
              Btn { text: root.currentHearted ? "Hearted" : "Heart"; iconText: "\u{F02D1}"; active: root.currentHearted; onClicked: root.toggleHeart(root.currentFile) }
              Btn { text: "Dislike"; iconText: "\u{F0512}"; enabled: !!root.currentInfo.id && !root.busy; onClicked: root.dislike(root.currentFile) }
              Btn { text: "Open on wallhaven"; iconText: "\u{F03CC}"; enabled: !!root.currentInfo.id; onClicked: root.openPage(root.currentInfo.id) }
            }
            T {
              width: parent.width
              wrapMode: Text.Wrap
              opacity: 0.7
              font.pixelSize: Style.font.caption
              text: "Dislike: it never comes back, leaves your history, hearts and downloads, and a new one of the same kind (SFW/NSFW) replaces it. It blocks nothing else: pick the tags yourself below."
            }
          }

          ChipBox {
            anchors.top: nowImageBox.bottom
            anchors.topMargin: 18
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            title: "Creator and tags"
            chips: root.chipsFor(root.currentInfo)
            emptyText: root.currentInfo.error ? "Tags need the internet" : (root.currentInfo.id ? "Loading…" : "Only wallhaven wallpapers have tags")
            onChipClicked: function(c, button, mods) { if (c.kind === "user") root.userAction(c, button); else root.tagAction(c, button, mods) }
          }
        }

        // ===== Dry run =====
        Item {
          anchors.fill: parent
          visible: root.currentPage === "dry"

          Flow {
            id: dryBar
            width: parent.width
            spacing: 10
            ButtonGroup {
              width: 330
              value: root.dryMode
              focusable: false
              foreground: root.fg
              fontFamily: root.font
              fontSize: Style.font.bodySmall
              options: [{ value: "sfw", label: "SFW" }, { value: "sketchy", label: "Sketchy" }, { value: "nsfw", label: "NSFW" }]
              onChanged: function(v) { root.dryMode = v }
            }
            TextField {
              id: dryWords
              width: 300
              placeholderText: "words (optional), e.g. city night, like:<id>"
              foreground: root.fg
              font.family: root.font
              font.pixelSize: Style.font.bodySmall
              onAccepted: root.dryRun(text)
            }
            Btn { text: root.dryRunning ? "Running…" : "Run dry run"; iconText: "\u{F040A}"; active: true; enabled: !root.dryRunning; onClicked: root.dryRun(dryWords.text) }
          }
          T {
            id: dryNote
            anchors.top: dryBar.bottom
            anchors.topMargin: 8
            width: parent.width
            wrapMode: Text.Wrap
            opacity: 0.6
            font.pixelSize: Style.font.caption
            text: "Changes nothing: no wallpaper is set and nothing is marked as seen. Each run rolls the route afresh, so run it a few times to see favourites come up. A pick with a blocked tag found here is skipped for good."
          }

          Item {
            anchors.top: dryNote.bottom
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // Steps
            Rectangle {
              id: stepsBox
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: parent.width * 0.58
              radius: 10
              color: root.tint(0.04)

              T {
                anchors.centerIn: parent
                visible: root.trace.length === 0 && root.dryError === ""
                text: root.dryRunning ? "Asking wallhaven…" : "Press Run dry run"
                opacity: 0.5
              }
              T {
                anchors.centerIn: parent
                width: parent.width - 40
                visible: root.dryError !== "" && root.trace.length === 0
                text: root.dryError
                color: root.urgent
                wrapMode: Text.Wrap
              }

              ListView {
                id: stepsList
                anchors.fill: parent
                anchors.margins: 14
                clip: true
                spacing: 10
                model: root.trace
                delegate: Row {
                  required property var modelData
                  width: stepsList.width
                  spacing: 10
                  Rectangle {
                    width: 10; height: 10; radius: 5
                    y: 5
                    color: modelData.step === "pick" ? root.accent
                      : (modelData.step === "check" && !modelData.ok) || modelData.step === "fallback" ? root.urgent
                      : modelData.step === "route" && modelData.route === "favourite" ? root.accent
                      : root.tint(0.4)
                  }
                  Column {
                    width: parent.width - 20
                    spacing: 2
                    T { text: root.stepTitle(modelData); font.bold: true; font.pixelSize: Style.font.bodySmall }
                    T { width: parent.width; text: root.stepText(modelData); wrapMode: Text.Wrap; opacity: 0.75; font.pixelSize: Style.font.caption }
                  }
                }
                WheelScroll { flickable: stepsList }
              }
            }

            // Result
            Column {
              anchors.left: stepsBox.right
              anchors.leftMargin: 18
              anchors.right: parent.right
              anchors.top: parent.top
              spacing: 10
              visible: root.dryPick !== null

              T { text: "The pick"; opacity: 0.6; font.pixelSize: Style.font.caption }
              Rectangle {
                width: parent.width
                height: width * 2 / 3
                radius: 10
                clip: true
                color: root.tint(0.05)
                Image {
                  anchors.fill: parent
                  source: root.dryPick && /^https:\/\/th\.wallhaven\.cc\//.test(root.dryPick.thumb) ? root.dryPick.thumb : ""
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                }
              }
              T { text: root.dryPick ? root.dryPick.id + "  ·  " + root.dryPick.how : ""; font.bold: true }
              Flow {
                width: parent.width
                spacing: 8
                Btn { text: "Use this wallpaper"; iconText: "\u{F012C}"; active: true; enabled: !root.busy; onClicked: root.setWallpaper(["wallhaven:" + root.dryPick.id], "Setting " + root.dryPick.id + "…") }
                Btn { text: "Tags"; iconText: "\u{F04F9}"; onClicked: { root.select({ id: root.dryPick.id, thumb: root.dryPick.thumb }); root.currentPage = "history" } }
                Btn { text: "Open on wallhaven"; iconText: "\u{F03CC}"; onClicked: root.openPage(root.dryPick.id) }
              }
            }
          }
        }

        // ===== History and Hearted share the detail panel =====
        Item {
          anchors.fill: parent
          visible: root.currentPage === "history" || root.currentPage === "hearted"

          Row {
            id: histBar
            spacing: 10
            visible: root.currentPage === "history"
            ButtonGroup {
              width: 460
              value: root.historyFilter
              focusable: false
              foreground: root.fg
              fontFamily: root.font
              fontSize: Style.font.bodySmall
              options: [
                { value: "all", label: "All " + root.history.length },
                { value: "set", label: "Set by x00-wall" },
                { value: "hearted", label: "Hearted" },
                { value: "disliked", label: "Disliked" }
              ]
              onChanged: function(v) { root.historyFilter = v }
            }
          }
          T {
            visible: root.currentPage === "hearted"
            text: root.hearted.length + " hearted wallpapers (~/Pictures/Wallhaven/Favorites)"
            opacity: 0.7
          }

          GridView {
            id: grid
            anchors.top: parent.top
            anchors.topMargin: 52
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: parent.width * 0.62
            cellWidth: Math.floor(width / Math.max(2, Math.round(width / 210)))
            cellHeight: cellWidth * 0.72
            clip: true
            model: root.currentPage === "history" ? root.historyShown : root.hearted
            WheelScroll { flickable: grid }
            delegate: Item {
              required property var modelData
              width: grid.cellWidth
              height: grid.cellHeight
              readonly property bool isSel: root.selected && root.selected.id === modelData.id && (!modelData.file || root.selected.file === modelData.file)
              Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: 8
                clip: true
                color: root.tint(0.06)
                border.width: parent.isSel ? 3 : 0
                border.color: root.accent
                Image {
                  anchors.fill: parent
                  anchors.margins: parent.border.width
                  source: modelData.file ? "file://" + modelData.file
                    : (/^https:\/\/th\.wallhaven\.cc\//.test(modelData.thumb || "") ? modelData.thumb : "")
                  sourceSize.width: 320
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  opacity: modelData.disliked ? 0.35 : 1
                }
                Rectangle {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  height: 22
                  color: Qt.rgba(root.bg.r, root.bg.g, root.bg.b, 0.75)
                  T {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    width: parent.width - 12
                    elide: Text.ElideRight
                    font.pixelSize: Style.font.caption
                    text: (modelData.hearted ? "♥ " : "") + (modelData.disliked ? "\u{F0512} " : "")
                      + (modelData.file ? (modelData.id || modelData.file.split("/").pop()) : root.fmtDate(modelData.ts) + (modelData.how && modelData.how !== "earlier" ? "  ·  " + modelData.how : ""))
                  }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.select(modelData) }
              }
            }
          }

          // Detail
          Column {
            anchors.left: grid.right
            anchors.leftMargin: 18
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 52
            anchors.bottom: parent.bottom
            spacing: 10

            T { visible: !root.selected; text: "Pick a wallpaper on the left"; opacity: 0.5 }

            Rectangle {
              visible: !!root.selected
              width: parent.width
              height: width * 9 / 16
              radius: 10
              clip: true
              color: root.tint(0.05)
              Image {
                anchors.fill: parent
                source: !root.selected ? "" : (root.selected.file ? "file://" + root.selected.file
                  : "https://th.wallhaven.cc/lg/" + String(root.selected.id).slice(0, 2) + "/" + root.selected.id + ".jpg")
                sourceSize.width: 900
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
              }
            }
            T {
              visible: !!root.selected
              width: parent.width
              elide: Text.ElideRight
              font.bold: true
              text: root.selected ? (root.selected.id ? "wallhaven " + root.selected.id : root.selected.file.split("/").pop())
                + (root.selected.ts !== undefined ? "  ·  " + root.fmtDate(root.selected.ts) : "") : ""
            }
            Flow {
              visible: !!root.selected
              width: parent.width
              spacing: 8
              Btn {
                text: "Use"
                iconText: "\u{F012C}"
                active: true
                enabled: !root.busy && !!root.selected && (!!root.selected.file || !!root.selected.id)
                onClicked: root.selected.file ? root.setWallpaper([root.selected.file], "Setting it…") : root.setWallpaper(["wallhaven:" + root.selected.id], "Setting " + root.selected.id + "…")
              }
              Btn { visible: !!root.selected && !!root.selected.file; text: "Unheart"; iconText: "\u{F02D1}"; onClicked: { root.toggleHeart(root.selected.file); root.selected = null } }
              Btn { visible: !!root.selected && !!root.selected.id && !root.selected.disliked; text: "Dislike"; iconText: "\u{F0512}"; onClicked: root.dislike(root.selected.id) }
              Btn { visible: !!root.selected && !!root.selected.id; text: "More like this"; iconText: "\u{F040A}"; onClicked: { root.currentPage = "dry"; dryWords.text = "like:" + root.selected.id; root.dryRun(dryWords.text) } }
              Btn { visible: !!root.selected && !!root.selected.id; text: "Open"; iconText: "\u{F03CC}"; onClicked: root.openPage(root.selected.id) }
            }
            ChipBox {
              visible: !!root.selected && !!root.selected.id
              width: parent.width
              height: Math.max(120, parent.height - y)
              title: "Creator and tags"
              chips: root.chipsFor(root.selectedInfo)
              emptyText: root.selectedInfo.error ? "Tags need the internet" : "Loading…"
              onChipClicked: function(c, button, mods) { if (c.kind === "user") root.userAction(c, button); else root.tagAction(c, button, mods) }
            }
          }
        }

        // ===== Taste =====
        Flickable {
          id: tasteScroll
          anchors.fill: parent
          visible: root.currentPage === "taste"
          contentHeight: tasteCol.implicitHeight
          clip: true
          WheelScroll { flickable: tasteScroll }

          Column {
            id: tasteCol
            width: tasteScroll.width
            spacing: 16

            T { text: "Your taste"; font.pixelSize: Style.font.title; font.bold: true }
            T {
              width: parent.width
              wrapMode: Text.Wrap
              opacity: 0.7
              font.pixelSize: Style.font.bodySmall
              text: "Blocked tags, keywords and creators never come: they leave the search, and each pick's own tags and creator are checked. Favourite tags and followed creators lead some picks (see Balance). Click a chip to remove it. Tags are added from a wallpaper's chips (Now, History, or the desktop picker): click to block, right-click for a favourite, Shift+click to block the keyword."
            }

            Row {
              spacing: 10
              TextField {
                id: wordField
                width: 260
                placeholderText: "keyword, e.g. nikke"
                foreground: root.fg
                font.family: root.font
                font.pixelSize: Style.font.bodySmall
                onAccepted: blockWordBtn.clicked()
              }
              Btn { id: blockWordBtn; text: "Block keyword"; iconText: "⊘"; onClicked: { if (wordField.text.trim().length >= 3) { root.edit(["word", "block", wordField.text.trim()], "Keyword blocked: " + wordField.text.trim()); wordField.text = "" } else root.say("Keywords need 3 letters or more") } }
            }
            Row {
              spacing: 10
              TextField {
                id: userField
                width: 260
                placeholderText: "creator (wallhaven username)"
                foreground: root.fg
                font.family: root.font
                font.pixelSize: Style.font.bodySmall
                onAccepted: followBtn.clicked()
              }
              Btn { id: followBtn; text: "Follow"; iconText: "★"; onClicked: { var u = userField.text.trim(); if (/^[A-Za-z0-9._-]{1,40}$/.test(u)) { root.edit(["user", "like", u], "Following " + u); userField.text = "" } else root.say("That isn't a wallhaven username") } }
              Btn { text: "Block"; iconText: "⊘"; onClicked: { var u = userField.text.trim(); if (/^[A-Za-z0-9._-]{1,40}$/.test(u)) { root.edit(["user", "block", u], "Blocked " + u); userField.text = "" } else root.say("That isn't a wallhaven username") } }
            }

            ChipBox { width: parent.width; height: 170; title: "Blocked  ·  " + root.tasteBlocked.length; chips: root.tasteBlocked; emptyText: "Nothing blocked"; onChipClicked: function(c) { root.removePref(c) } }
            ChipBox { width: parent.width; height: 130; title: "Favourite tags  ·  " + root.tasteLikedTags.length; chips: root.tasteLikedTags; emptyText: "No favourite tags yet: right-click a tag"; onChipClicked: function(c) { root.removePref(c) } }
            ChipBox { width: parent.width; height: 130; title: "Followed creators  ·  " + root.tasteFollowed.length; chips: root.tasteFollowed; emptyText: "Not following anyone: right-click a creator chip, or add one above"; onChipClicked: function(c) { root.removePref(c) } }
          }
        }

        // ===== Balance =====
        Flickable {
          id: balScroll
          anchors.fill: parent
          visible: root.currentPage === "balance"
          contentHeight: balCol.implicitHeight
          clip: true
          WheelScroll { flickable: balScroll }

          Column {
            id: balCol
            width: balScroll.width
            spacing: 16

            T { text: "Balance"; font.pixelSize: Style.font.title; font.bold: true }
            T {
              width: parent.width
              wrapMode: Text.Wrap
              opacity: 0.75
              font.pixelSize: Style.font.bodySmall
              text: "Each new wallpaper rolls a number from 0 to 99. Below the share, the pick starts from a favourite: the favourite tag, followed creator or “like my hearted wallpapers” that has waited longest. Otherwise it's a random pick from the past month's top list. A favourite never leads two picks in a row, and the never-repeat list and your blocks apply to both, so favourites only ever bring new wallpapers. A favourite with nothing new left hands over to the top list."
            }

            Flow {
              width: parent.width
              spacing: 16
              T { height: 24; verticalAlignment: Text.AlignVCenter; text: "Share"; font.bold: true }
              PanelSlider {
                id: shareSlider
                height: 24
                width: 320
                minimum: 0
                maximum: 50
                step: 5
                integer: true
                value: root.prefs ? root.prefs.likeShare : 25
                fillColor: root.fg
                knobColor: root.fg
                onReleased: function(v) { root.setShare(v) }
              }
              T {
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: Math.round(shareSlider.liveValue) + "% of normal picks  ≈  " + Math.floor(Math.round(shareSlider.liveValue) / (100 + Math.round(shareSlider.liveValue)) * 100) + "% of all picks"
              }
            }

            Grid {
              columns: 4
              columnSpacing: 30
              rowSpacing: 6
              Repeater {
                model: root.stats ? [
                  ["Never shown again", root.stats.seen], ["Logged picks", root.stats.logged],
                  ["Hearted", root.stats.hearted], ["Disliked", root.stats.disliked],
                  ["Blocked", root.stats.blocked], ["Favourites", root.stats.liked + (root.stats.hearted > 0 ? 1 : 0)],
                  ["Last pick", root.stats.lastWasFav ? "favourite" : "top list"], ["Next pick", root.stats.lastWasFav ? "top list (no two in a row)" : "rolls"]
                ] : []
                delegate: Column {
                  required property var modelData
                  T { text: modelData[0]; opacity: 0.6; font.pixelSize: Style.font.caption }
                  T { text: String(modelData[1]); font.pixelSize: Style.font.subtitle; font.bold: true }
                }
              }
            }

            Row {
              spacing: 10
              Btn { text: "Simulate 100 picks"; iconText: "\u{F040A}"; active: true; onClicked: root.simulate(100) }
              Btn { text: "Simulate 1000"; onClicked: root.simulate(1000) }
            }
            T {
              visible: !!root.sim
              text: root.sim ? root.sim.favourite + " of " + root.sim.picks + " started from a favourite (" + Math.round(root.sim.favourite / root.sim.picks * 100) + "%), " + root.sim.toplist + " from the top list. Nothing was recorded." : ""
            }
            Flow {
              visible: !!root.sim
              width: parent.width
              spacing: 3
              Repeater {
                model: root.sim ? root.sim.sequence.slice(0, 200).split("") : []
                delegate: Rectangle {
                  required property string modelData
                  width: 12; height: 12; radius: 3
                  color: modelData === "F" ? root.accent : root.tint(0.18)
                }
              }
            }
            T { visible: !!root.sim; text: "■ accent = favourite   ■ grey = top list   (first 200 picks)"; opacity: 0.6; font.pixelSize: Style.font.caption }
            Column {
              visible: !!root.sim && root.sim.per.length > 0
              spacing: 4
              T { text: "Turns per favourite"; font.bold: true }
              Repeater {
                model: root.sim ? root.sim.per : []
                delegate: T { required property var modelData; text: modelData.count + "  ·  " + modelData.name }
              }
            }
            T {
              visible: !!root.sim && root.sim.per.length === 0
              text: "No favourites yet: every pick is a top-list pick."
              opacity: 0.6
            }
          }
        }
      }
    }
  }

  // ---- small components ----------------------------------------------------
  component T: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: root.font
    font.pixelSize: Style.font.body
  }

  component Btn: Button {
    foreground: root.fg
    fontFamily: root.font
    fontSize: Style.font.bodySmall
    iconSize: Style.font.body
    bordered: true
    opacity: enabled ? 1 : 0.4
  }

  // A titled box of chips. chipClicked(chip, button, modifiers).
  component ChipBox: Rectangle {
    id: box
    property string title: ""
    property var chips: []
    property string emptyText: ""
    signal chipClicked(var chip, int button, int modifiers)
    radius: 10
    color: root.tint(0.04)
    border.width: 1
    border.color: root.tint(0.1)

    T { id: boxTitle; x: 14; y: 10; text: box.title; font.bold: true; font.pixelSize: Style.font.bodySmall }
    T {
      anchors.right: parent.right; anchors.rightMargin: 14; y: 10
      text: "click: block  ·  right-click: favourite / follow  ·  Shift+click: block keyword"
      opacity: 0.45; font.pixelSize: Style.font.caption
      visible: box.chips.length > 0 && box.chips.some(function(c) { return c.state !== "blocked" && c.state !== "word" && c.state !== "liked" })
    }
    T { anchors.centerIn: parent; visible: box.chips.length === 0; text: box.emptyText; opacity: 0.5; font.pixelSize: Style.font.bodySmall }

    Flickable {
      id: chipScroll
      anchors.fill: parent
      anchors.topMargin: boxTitle.y + boxTitle.height + 10
      anchors.leftMargin: 12
      anchors.rightMargin: 12
      anchors.bottomMargin: 10
      contentHeight: chipFlow.implicitHeight
      clip: true
      WheelScroll { flickable: chipScroll }
      Flow {
        id: chipFlow
        width: chipScroll.width
        spacing: 6
        Repeater {
          model: box.chips
          delegate: Rectangle {
            id: chip
            required property var modelData
            readonly property string st: modelData.state || ""
            width: chipLabel.implicitWidth + 20
            height: chipLabel.implicitHeight + 8
            radius: height / 2
            color: st === "blocked" ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, chipMouse.containsMouse ? 0.5 : 0.35)
              : st === "liked" ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, chipMouse.containsMouse ? 0.5 : 0.35)
              : root.tint(chipMouse.containsMouse ? 0.14 : 0.07)
            border.width: st === "word" || modelData.kind === "user" ? 2 : 1
            border.color: st === "blocked" || st === "word" ? root.urgent : st === "liked" ? root.accent : root.tint(0.2)
            T {
              id: chipLabel
              anchors.centerIn: parent
              text: (chip.st === "blocked" || chip.st === "word" ? "⊘ " : chip.st === "liked" ? "★ " : "") + chip.modelData.label
              font.pixelSize: Style.font.bodySmall
              font.strikeout: chip.st === "blocked" || chip.st === "word"
              font.bold: chip.modelData.kind === "user"
            }
            MouseArea {
              id: chipMouse
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
              cursorShape: Qt.PointingHandCursor
              onClicked: function(mouse) { box.chipClicked(chip.modelData, mouse.button, mouse.modifiers) }
            }
          }
        }
      }
    }
  }
}
