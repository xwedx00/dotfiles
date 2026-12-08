import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// x00 notification center: a bell after the clock, and a panel with the
// notification queue (every popup lands here after 5 seconds; see the
// x00.notifications daemon), Saved for later, and Snoozed.
//
// Data:
//   queue    ~/.local/state/omarchy/notifications/history.json (the daemon's)
//   saved,   ~/.local/state/x00/notification-center.json (ours)
//   snoozed
// Removing from the queue goes through the daemon's IPC (forget*), so the
// daemon stays the only writer of its file. Snoozed notifications come back
// as new notifications (notify-send) when their time is up.
Panel {
  id: root
  moduleName: "x00.notification-center"
  ipcTarget: "x00.notification-center"
  manageIpc: false

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string home: Quickshell.env("HOME")
  readonly property string historyPath: home + "/.local/state/omarchy/notifications/history.json"
  readonly property string statePath: home + "/.local/state/x00/notification-center.json"

  // ------------------------------------------------------------ data
  property var queueRows: []
  property var centerState: Model.parseState("")
  readonly property var savedRows: Model.rows(centerState.saved)
  readonly property var snoozedRows: Model.rows(centerState.snoozed).sort(function(a, b) { return a.until - b.until })
  readonly property int unreadCount: Model.unread(queueRows, centerState.lastSeen)

  property string tab: "queue"           // queue | saved | snoozed
  property string query: ""
  property bool searching: false
  property int selectedIndex: -1
  property string snoozeKey: ""          // the card showing snooze choices
  property double now: Date.now() / 1000
  property bool dnd: false
  property bool stateLoaded: false

  readonly property var currentRows: tab === "saved" ? savedRows : (tab === "snoozed" ? snoozedRows : queueRows)
  readonly property var groupList: Model.groups(currentRows, query)
  // Rows in the order they are drawn, skipping collapsed groups: what the
  // keyboard cursor walks.
  readonly property var flatRows: {
    var out = []
    for (var i = 0; i < groupList.length; i++) {
      var g = groupList[i]
      if (isCollapsed(g.app)) continue
      for (var j = 0; j < g.items.length; j++) out.push(g.items[j])
    }
    return out
  }
  readonly property var selectedRow: selectedIndex >= 0 && selectedIndex < flatRows.length ? flatRows[selectedIndex] : null

  function indexOfKey(key) {
    for (var i = 0; i < flatRows.length; i++) if (flatRows[i].key === key) return i
    return -1
  }

  function isCollapsed(app) { return !!(centerState.collapsed && centerState.collapsed[tab + ":" + app]) }

  FileView {
    id: historyFile
    path: root.historyPath
    watchChanges: true
    printErrors: false
    onLoaded: root.queueRows = Model.rows(Model.parseJson(text(), []))
    onLoadFailed: root.queueRows = []
    onFileChanged: reload()
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    printErrors: false
    onLoaded: { root.centerState = Model.parseState(text()); root.stateLoaded = true; root.armSnooze() }
    onLoadFailed: { root.stateLoaded = true }
    onFileChanged: reload()
  }

  function saveState(next) {
    centerState = next
    stateDir.running = true
    stateFile.setText(Model.serialiseState(next))
    armSnooze()
  }

  Process { id: stateDir; command: ["mkdir", "-p", root.home + "/.local/state/x00"] }

  function copyState() {
    return {
      lastSeen: centerState.lastSeen,
      saved: centerState.saved.slice(),
      snoozed: centerState.snoozed.slice(),
      collapsed: Object.assign({}, centerState.collapsed)
    }
  }

  // ------------------------------------------------------------ commands
  // Argument lists only, never a shell: notification text is untrusted.
  property var pending: []
  function run(argv) {
    pending = pending.concat([argv])
    if (!runner.running) runNext()
  }
  function runNext() {
    if (pending.length === 0) return
    runner.command = pending[0]
    pending = pending.slice(1)
    runner.running = true
  }
  Process {
    id: runner
    onExited: root.runNext()
  }

  function forget(key) { run(["omarchy-shell", "notifications", "forget", key]) }

  // ------------------------------------------------------------ actions
  function dismiss(r) {
    if (!r) return
    if (tab === "saved") {
      var s = copyState()
      s.saved = s.saved.filter(function(e) { return e.key !== r.key })
      saveState(s)
    } else if (tab === "snoozed") {
      var z = copyState()
      z.snoozed = z.snoozed.filter(function(e) { return e.key !== r.key })
      saveState(z)
    } else {
      forget(r.key)
      queueRows = queueRows.filter(function(q) { return q.key !== r.key })
    }
    keepSelection()
  }

  function dismissGroup(app) {
    if (tab === "queue") {
      run(["omarchy-shell", "notifications", "forgetApp", app])
      queueRows = queueRows.filter(function(q) { return q.app !== app })
    } else {
      var s = copyState()
      var list = tab === "saved" ? "saved" : "snoozed"
      s[list] = s[list].filter(function(e) { return Model.row(e) && Model.row(e).app !== app })
      saveState(s)
    }
    keepSelection()
  }

  function clearTab() {
    if (tab === "queue") {
      run(["omarchy-shell", "notifications", "forgetAll"])
      queueRows = []
    } else {
      var s = copyState()
      s[tab === "saved" ? "saved" : "snoozed"] = []
      saveState(s)
    }
    selectedIndex = -1
  }

  function saveForLater(r) {
    if (!r) return
    var s = copyState()
    if (tab === "saved") {           // toggles: unsave
      s.saved = s.saved.filter(function(e) { return e.key !== r.key })
    } else {
      var copy = Object.assign({}, r.entry, { saved_ts: Date.now() / 1000 })
      delete copy.until
      s.saved = [copy].concat(s.saved.filter(function(e) { return e.key !== r.key }))
      if (tab === "snoozed") s.snoozed = s.snoozed.filter(function(e) { return e.key !== r.key })
      else forget(r.key)
      if (tab === "queue") queueRows = queueRows.filter(function(q) { return q.key !== r.key })
    }
    saveState(s)
    keepSelection()
  }

  function snooze(r, choice) {
    if (!r) return
    var s = copyState()
    var copy = Object.assign({}, r.entry, { until: Model.snoozeUntil(choice, Date.now()) })
    s.snoozed = [copy].concat(s.snoozed.filter(function(e) { return e.key !== r.key }))
    if (tab === "saved") s.saved = s.saved.filter(function(e) { return e.key !== r.key })
    if (tab === "queue") {
      forget(r.key)
      queueRows = queueRows.filter(function(q) { return q.key !== r.key })
    }
    snoozeKey = ""
    saveState(s)
    keepSelection()
  }

  // A snoozed notification comes back as a fresh one: a popup for 5 seconds,
  // then the queue.
  function repost(r) {
    var argv = ["notify-send", "-a", r.app, "-u", Model.urgencyName(r.urgency)]
    if (r.appIcon && /^[A-Za-z0-9._\/-]+$/.test(r.appIcon)) argv.push("-i", r.appIcon)
    argv.push("--", r.summary || r.app, r.body)
    run(argv)
  }

  function wake(r) {
    var s = copyState()
    s.snoozed = s.snoozed.filter(function(e) { return e.key !== r.key })
    saveState(s)
    repost(r)
    keepSelection()
  }

  function copyText(r) {
    if (!r) return
    run(["wl-copy", "--", (r.summary ? r.summary + "\n" : "") + r.body])
  }

  function windowFor(r) {
    if (!r) return null
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    var clients = []
    for (var i = 0; i < list.length; i++) {
      var ipc = list[i].lastIpcObject
      if (ipc) clients.push({ "class": ipc["class"], initialClass: ipc.initialClass, address: ipc.address, focusHistoryID: ipc.focusHistoryID })
    }
    return Model.windowFor(r.app, clients)
  }

  function openApp(r) {
    var win = windowFor(r)
    if (!win) return false
    Hyprland.dispatch('hl.dsp.focus({window = hl.get_window("address:' + win.address + '")})')
    close()
    return true
  }

  function toggleGroup(app) {
    var s = copyState()
    var k = tab + ":" + app
    if (s.collapsed[k]) delete s.collapsed[k]
    else s.collapsed[k] = true
    saveState(s)
    keepSelection()
  }

  function toggleDnd() {
    dnd = !dnd
    run(["omarchy-shell", "notifications", "setDnd", dnd ? "on" : "off"])
  }

  function markSeen() {
    var newest = 0
    for (var i = 0; i < queueRows.length; i++) newest = Math.max(newest, queueRows[i].closedTs)
    if (newest > centerState.lastSeen) {
      var s = copyState()
      s.lastSeen = newest
      saveState(s)
    }
  }

  function setTab(next) {
    tab = next
    snoozeKey = ""
    selectedIndex = flatRows.length > 0 ? 0 : -1
  }

  function keepSelection() {
    Qt.callLater(function() {
      if (root.flatRows.length === 0) root.selectedIndex = -1
      else root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.flatRows.length - 1))
    })
  }

  function move(dy) {
    if (flatRows.length === 0) { selectedIndex = -1; return }
    selectedIndex = selectedIndex < 0 ? 0 : Math.max(0, Math.min(flatRows.length - 1, selectedIndex + dy))
    snoozeKey = ""
  }

  function textKey(t) {
    var r = selectedRow
    switch (t) {
    case "/": searching = true; return
    case "1": setTab("queue"); return
    case "2": setTab("saved"); return
    case "3": setTab("snoozed"); return
    case "d": toggleDnd(); return
    case "C": clearTab(); return
    case "s": saveForLater(r); return
    case "z": if (r) snoozeKey = snoozeKey === r.key ? "" : r.key; return
    case "c": copyText(r); return
    case "o": openApp(r); return
    case "w": if (r && tab === "snoozed") wake(r); return
    }
    if (snoozeKey && r && snoozeKey === r.key) {
      var choice = { "a": "15m", "b": "1h", "e": "3h", "t": "tonight", "m": "tomorrow" }[t]
      if (choice) snooze(r, choice)
    }
  }

  // ------------------------------------------------------------ snooze clock
  // One timer, armed for the next snooze to end (re-checked at least every
  // 5 minutes so a suspend doesn't leave it late); idle with nothing snoozed.
  function armSnooze() {
    if (!centerState.snoozed || centerState.snoozed.length === 0) { snoozeTimer.stop(); return }
    var next = Infinity
    for (var i = 0; i < centerState.snoozed.length; i++) next = Math.min(next, Number(centerState.snoozed[i].until) || 0)
    var wait = Math.max(1000, Math.min(300000, next * 1000 - Date.now()))
    snoozeTimer.interval = wait
    snoozeTimer.restart()
  }
  Timer {
    id: snoozeTimer
    repeat: false
    onTriggered: {
      var nowS = Date.now() / 1000
      var due = Model.rows(root.centerState.snoozed).filter(function(r) { return r.until <= nowS })
      if (due.length > 0) {
        var s = root.copyState()
        s.snoozed = s.snoozed.filter(function(e) { return !(Number(e.until) <= nowS) })
        root.saveState(s)
        for (var i = 0; i < due.length; i++) root.repost(due[i])
      } else {
        root.armSnooze()
      }
    }
  }

  // Relative times tick only while the panel is open.
  Timer { interval: 30000; running: root.opened; repeat: true; onTriggered: root.now = Date.now() / 1000 }

  Process {
    id: dndProbe
    command: ["omarchy-shell", "notifications", "isDnd"]
    stdout: StdioCollector { onStreamFinished: root.dnd = String(text).trim() === "on" }
  }

  onOpenedChanged: {
    if (opened) {
      now = Date.now() / 1000
      historyFile.reload()
      dndProbe.running = true
      tab = "queue"
      query = ""
      searching = false
      snoozeKey = ""
      selectedIndex = -1
    } else {
      markSeen()
    }
  }

  ShellIpc {
    target: "x00.notification-center"
    function open() { root.open() }
    function close() { root.close() }
    function toggle() { root.toggle() }
    function counts(): string {
      return JSON.stringify({ queue: root.queueRows.length, unread: root.unreadCount,
                              saved: root.savedRows.length, snoozed: root.snoozedRows.length })
    }
    // For scripts and testing: act on a queue row by its key.
    function save(key: string): string {
      var r = root.queueRows.filter(function(q) { return q.key === key })[0]
      if (!r) return "none"
      var was = root.tab; root.tab = "queue"; root.saveForLater(r); root.tab = was
      return "ok"
    }
    function snoozeFor(key: string, choice: string): string {
      var r = root.queueRows.filter(function(q) { return q.key === key })[0]
      if (!r) return "none"
      var was = root.tab; root.tab = "queue"; root.snooze(r, choice); root.tab = was
      return "ok"
    }
  }

  // ------------------------------------------------------------ bar icon
  readonly property string bellGlyph: dnd ? "\u{F0A91}" : (unreadCount > 0 ? "\u{F0178}" : "\u{F009C}")

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.bellGlyph
    labelText: root.unreadCount > 0 ? Commons.I18n.formatNumber(Math.min(99, root.unreadCount)) : ""
    tooltipText: root.opened ? "" : strings.tn("tooltip.unread", root.unreadCount).arg(Commons.I18n.formatNumber(root.unreadCount))
    onPressed: function(b) {
      if (b === Qt.RightButton) root.toggleDnd()
      else root.toggle()
    }
  }

  // ------------------------------------------------------------ panel
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(440))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(620))

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      blocked: searchInput.activeFocus
      onMoveRequested: function(dx, dy) {
        if (dx !== 0) {
          var tabs = ["queue", "saved", "snoozed"]
          root.setTab(tabs[(tabs.indexOf(root.tab) + dx + 3) % 3])
        } else root.move(dy)
      }
      onActivateRequested: {
        var r = root.selectedRow
        if (!r) return
        if (root.tab === "snoozed") root.wake(r)
        else root.openApp(r)
      }
      onDeleteRequested: root.dismiss(root.selectedRow)
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t, modifiers) { root.textKey(t) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Style.space(10)

        // ---------- Header ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(titleCol.implicitHeight, headerButtons.implicitHeight)

          Column {
            id: titleCol
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            PlainText {
              text: strings.t("title")
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }
            PlainText {
              text: root.dnd ? strings.t("dnd.on")
                : (root.unreadCount > 0 ? strings.tn("header.unread", root.unreadCount).arg(Commons.I18n.formatNumber(root.unreadCount))
                                        : strings.t("header.caughtUp"))
              opacity: 0.6
              font.pixelSize: Style.font.caption
            }
          }

          Row {
            id: headerButtons
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)

            PanelActionButton {
              iconText: root.dnd ? "\u{F0A91}" : "\u{F0A93}"
              tooltipText: root.dnd ? strings.t("dnd.turnOff") : strings.t("dnd.turnOn")
              foreground: root.dnd ? Commons.Color.accent : root.bar.foreground
              fontFamily: root.bar.fontFamily
              bordered: root.dnd
              onClicked: root.toggleDnd()
            }
            PanelActionButton {
              iconText: "\u{F0349}"
              tooltipText: strings.t("search")
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              bordered: root.searching || root.query !== ""
              onClicked: { root.searching = true; searchInput.forceActiveFocus() }
            }
            PanelActionButton {
              iconText: "\u{F0C62}"
              tooltipText: strings.t("clear." + root.tab)
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              enabled: root.currentRows.length > 0
              opacity: enabled ? 1 : 0.35
              onClicked: root.clearTab()
            }
          }
        }

        // ---------- Tabs ----------
        ButtonGroup {
          width: parent.width
          value: root.tab
          focusable: false
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          fontSize: Style.font.bodySmall
          options: [
            { value: "queue", icon: "\u{F009C}", label: strings.t("tab.queue") + (root.queueRows.length ? "  " + Commons.I18n.formatNumber(root.queueRows.length) : "") },
            { value: "saved", icon: "\u{F00C3}", label: strings.t("tab.saved") + (root.savedRows.length ? "  " + Commons.I18n.formatNumber(root.savedRows.length) : "") },
            { value: "snoozed", icon: "\u{F068E}", label: strings.t("tab.snoozed") + (root.snoozedRows.length ? "  " + Commons.I18n.formatNumber(root.snoozedRows.length) : "") }
          ]
          onChanged: function(v) { root.setTab(v) }
        }

        // ---------- Search ----------
        Rectangle {
          width: parent.width
          visible: root.searching || root.query !== ""
          implicitHeight: Style.space(32)
          radius: Style.space(6)
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, searchInput.activeFocus ? 0.5 : 0.2)

          PlainText {
            id: searchIcon
            anchors.left: parent.left
            anchors.leftMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F0349}"
            opacity: 0.6
          }
          FilterInput {
            id: searchInput
            anchors.left: searchIcon.right
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            focus: false
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.bodySmall
            text: root.query
            onTextChanged: { root.query = text; root.keepSelection() }
            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                  || event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                if (event.key === Qt.Key_Escape && text === "") root.searching = false
                keyCatcher.forceActiveFocus()
                event.accepted = true
              }
            }
            onVisibleChanged: if (visible && root.searching) forceActiveFocus()
          }
          PlainText {
            anchors.left: searchInput.left
            anchors.verticalCenter: parent.verticalCenter
            visible: searchInput.text === ""
            text: strings.t("searchHint")
            opacity: 0.4
            font.pixelSize: Style.font.bodySmall
          }
        }

        // ---------- List ----------
        Flickable {
          id: listScroll
          width: parent.width
          height: Math.min(listColumn.implicitHeight, Style.space(430))
          contentWidth: width
          contentHeight: listColumn.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height

          WheelScroll { flickable: listScroll }

          Column {
            id: listColumn
            width: listScroll.width
            spacing: Style.space(10)

            // Empty state
            Column {
              width: parent.width
              visible: root.groupList.length === 0
              topPadding: Style.space(28)
              bottomPadding: Style.space(28)
              spacing: Style.space(6)

              PlainText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.tab === "saved" ? "\u{F00C3}" : (root.tab === "snoozed" ? "\u{F068E}" : "\u{F012D}")
                font.pixelSize: Style.font.display
                opacity: 0.35
              }
              PlainText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.query !== "" ? strings.t("empty.search") : strings.t("empty." + root.tab)
                opacity: 0.6
                font.pixelSize: Style.font.bodySmall
              }
            }

            Repeater {
              model: root.groupList

              Column {
                id: groupBlock
                required property var modelData
                readonly property bool collapsed: root.isCollapsed(modelData.app)
                width: listColumn.width
                spacing: Style.space(6)

                // Group header: app, count, collapse, dismiss all from app
                Item {
                  width: parent.width
                  implicitHeight: Style.space(24)

                  Rectangle {
                    anchors.fill: parent
                    radius: Style.space(5)
                    color: root.bar.foreground
                    opacity: groupMouse.containsMouse ? 0.05 : 0
                  }
                  MouseArea {
                    id: groupMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleGroup(groupBlock.modelData.app)
                  }
                  PlainText {
                    id: groupChevron
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F0140}"
                    rotation: groupBlock.collapsed ? -90 : 0
                    opacity: 0.6
                    font.pixelSize: Style.font.caption
                  }
                  PlainText {
                    id: groupName
                    anchors.left: groupChevron.right
                    anchors.leftMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: groupBlock.modelData.app
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, parent.width * 0.6)
                  }
                  PlainText {
                    anchors.left: groupName.right
                    anchors.leftMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: Commons.I18n.formatNumber(groupBlock.modelData.items.length)
                    opacity: 0.5
                    font.pixelSize: Style.font.caption
                  }
                  PanelActionButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    iconText: "\u{F0156}"
                    fontSize: Style.font.bodySmall
                    tooltipText: strings.t("dismissApp").arg(groupBlock.modelData.app)
                    foreground: root.bar.foreground
                    fontFamily: root.bar.fontFamily
                    visible: groupMouse.containsMouse || hovered_
                    property bool hovered_: false
                    onHovered: function(h) { hovered_ = h }
                    onClicked: root.dismissGroup(groupBlock.modelData.app)
                  }
                }

                Repeater {
                  model: groupBlock.collapsed ? [] : groupBlock.modelData.items

                  NotificationCard {
                    required property var modelData
                    width: groupBlock.width
                    row: modelData
                  }
                }
              }
            }
          }
        }

        // ---------- Footer: keys ----------
        PlainText {
          width: parent.width
          wrapMode: Text.WordWrap
          horizontalAlignment: Text.AlignHCenter
          text: strings.t("keys." + root.tab)
          opacity: 0.4
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  // ------------------------------------------------------------ components
  component PlainText: Text {
    textFormat: Text.PlainText
    color: root.bar ? root.bar.foreground : Commons.Color.foreground
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: Style.font.body
  }

  component NotificationCard: Rectangle {
    id: card
    property var row: null
    readonly property int flatIndex: root.indexOfKey(row ? row.key : "")
    readonly property bool selected: !!(row && root.selectedRow && root.selectedRow.key === row.key)
    readonly property bool hot: cardMouse.containsMouse || selected
    readonly property bool choosingSnooze: root.snoozeKey === (row ? row.key : "")
    readonly property bool critical: row && row.urgency >= 2
    readonly property var win: hot && row ? root.windowFor(row) : null

    implicitHeight: cardColumn.implicitHeight + Style.space(20)
    radius: Style.space(8)
    color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, hot ? 0.08 : 0.04)
    border.width: selected ? 1 : 0
    border.color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.35)

    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    // Critical stripe
    Rectangle {
      visible: card.critical
      width: Style.space(3)
      radius: width / 2
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.margins: Style.space(6)
      color: Commons.Color.urgent
    }

    MouseArea {
      id: cardMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton
      cursorShape: card.win ? Qt.PointingHandCursor : Qt.ArrowCursor
      onContainsMouseChanged: if (containsMouse && card.flatIndex >= 0) root.selectedIndex = card.flatIndex
      onClicked: function(m) {
        if (m.button === Qt.MiddleButton) root.dismiss(card.row)
        else if (root.tab === "snoozed") root.wake(card.row)
        else root.openApp(card.row)
      }
    }

    Column {
      id: cardColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.leftMargin: Style.space(14)
      anchors.rightMargin: Style.space(12)
      anchors.topMargin: Style.space(10)
      spacing: Style.space(4)

      // summary + time
      Item {
        width: parent.width
        implicitHeight: Math.max(summaryText.implicitHeight, timeText.implicitHeight)

        PlainText {
          id: summaryText
          anchors.left: parent.left
          anchors.right: timeText.left
          anchors.rightMargin: Style.space(8)
          text: card.row ? (card.row.summary || card.row.app) : ""
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          elide: Text.ElideRight
        }
        PlainText {
          id: timeText
          anchors.right: parent.right
          text: {
            if (!card.row) return ""
            if (root.tab === "snoozed") {
              var d = new Date(card.row.until * 1000)
              return strings.t("snoozedUntil").arg(d.toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), Locale.ShortFormat))
            }
            var a = Model.ago(card.row.ts, root.now)
            return a.n ? strings.tn(a.key, a.n).arg(Commons.I18n.formatNumber(a.n)) : strings.t(a.key)
          }
          opacity: 0.5
          font.pixelSize: Style.font.caption
        }
      }

      PlainText {
        width: parent.width
        visible: text !== ""
        text: card.row ? card.row.body : ""
        wrapMode: Text.Wrap
        maximumLineCount: card.hot ? 8 : 3
        elide: Text.ElideRight
        opacity: 0.8
        font.pixelSize: Style.font.bodySmall
      }

      // Actions: shown on hover / selection
      Row {
        visible: card.hot && !card.choosingSnooze
        spacing: Style.space(4)
        topPadding: Style.space(4)

        CardButton {
          visible: !!card.win && root.tab !== "snoozed"
          iconText: "\u{F03CC}"; text: strings.t("action.open")
          onClicked: root.openApp(card.row)
        }
        CardButton {
          visible: root.tab === "snoozed"
          iconText: "\u{F009F}"; text: strings.t("action.wake")
          onClicked: root.wake(card.row)
        }
        CardButton {
          iconText: root.tab === "saved" ? "\u{F00C0}" : "\u{F00C3}"
          text: root.tab === "saved" ? strings.t("action.unsave") : strings.t("action.save")
          onClicked: root.saveForLater(card.row)
        }
        CardButton {
          visible: root.tab !== "snoozed"
          iconText: "\u{F068E}"; text: strings.t("action.snooze")
          onClicked: root.snoozeKey = card.row.key
        }
        CardButton {
          iconText: "\u{F018F}"; text: strings.t("action.copy")
          onClicked: root.copyText(card.row)
        }
        CardButton {
          iconText: "\u{F0156}"; text: strings.t("action.dismiss")
          onClicked: root.dismiss(card.row)
        }
      }

      // Snooze choices
      Column {
        visible: card.choosingSnooze
        width: parent.width
        spacing: Style.space(4)
        topPadding: Style.space(4)

        PlainText {
          text: strings.t("snoozeFor")
          opacity: 0.6
          font.pixelSize: Style.font.caption
        }
        Flow {
          width: parent.width
          spacing: Style.space(4)
          Repeater {
            model: [
              { choice: "15m", label: strings.t("snooze.15m"), key: "a" },
              { choice: "1h", label: strings.t("snooze.1h"), key: "b" },
              { choice: "3h", label: strings.t("snooze.3h"), key: "e" },
              { choice: "tonight", label: strings.t("snooze.tonight"), key: "t" },
              { choice: "tomorrow", label: strings.t("snooze.tomorrow"), key: "m" }
            ]
            CardButton {
              required property var modelData
              text: modelData.label
              tooltipText: modelData.key
              onClicked: root.snooze(card.row, modelData.choice)
            }
          }
          CardButton {
            text: strings.t("cancel")
            onClicked: root.snoozeKey = ""
          }
        }
      }
    }
  }

  component CardButton: Button {
    foreground: root.bar.foreground
    fontFamily: root.bar.fontFamily
    fontSize: Style.font.caption
    iconSize: Style.font.bodySmall
    bordered: true
    horizontalPadding: Style.space(8)
    verticalPadding: Style.space(3)
  }
}
