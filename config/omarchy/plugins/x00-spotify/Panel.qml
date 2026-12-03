import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SpotifyModel.js" as Model

// Spotify in the Omarchy bar, built on the same pieces as the stock media
// widget (omarchy.media): album art and the song's name on the bar, and a
// keyboard panel with the full controls.
//
// The F17 key reaches this widget as the Hyprland global shortcut
// "x00spotify:key" (bound in ~/.config/hypr/bindings.lua), so a keypress
// starts no process:
//   one press  - toggle the panel; if Spotify isn't running, start it quietly
//                on workspace 5 (or the first empty one after it) and open
//                the panel
//   two presses within 0.4s - bring up the Spotify window (starting it on
//                that workspace and switching there if it isn't running)
//
// Panel keys: Left/Right previous/next, Up cycles repeat, Down toggles
// shuffle, Space (or Enter) plays/pauses, Esc closes.
Panel {
  id: root
  moduleName: "x00.spotify"
  ipcTarget: "x00.spotify"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------- player
  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var player: Model.findSpotify(players)
  readonly property bool present: player !== null
  readonly property bool playing: present && !!player.isPlaying
  readonly property string title: present ? (player.trackTitle || "") : ""
  readonly property string artist: present ? (player.trackArtist || "") : ""
  readonly property string album: present ? (player.trackAlbum || "") : ""
  readonly property string artUrl: present ? (player.trackArtUrl || "") : ""
  readonly property bool hasTrack: title !== "" || artist !== ""
  readonly property bool shuffleOn: present && !!player.shuffle
  readonly property string loopName: loopNameOf(player)

  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property color barFg: bar ? bar.barForeground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property bool onVerticalBar: bar ? bar.vertical : false

  readonly property real maxLabelWidth: {
    var v = Number(setting("maxLabelWidth", 180))
    return isFinite(v) ? Math.max(60, Math.min(400, v)) : 180
  }

  // ------------------------------------------------------------- glyphs
  readonly property string gSpotify: String.fromCodePoint(0xF04C7)
  readonly property string gPrev: String.fromCodePoint(0xF04AE)
  readonly property string gNext: String.fromCodePoint(0xF04AD)
  readonly property string gPlay: String.fromCodePoint(0xF040A)
  readonly property string gPause: String.fromCodePoint(0xF03E4)
  readonly property string gShuffle: String.fromCodePoint(0xF049D)
  readonly property string gShuffleOff: String.fromCodePoint(0xF049E)
  readonly property string gRepeat: String.fromCodePoint(0xF0456)
  readonly property string gRepeatOff: String.fromCodePoint(0xF0457)
  readonly property string gRepeatOne: String.fromCodePoint(0xF0458)

  readonly property string repeatGlyph: loopName === "Track" ? gRepeatOne : loopName === "Playlist" ? gRepeat : gRepeatOff
  readonly property string repeatLabel: loopName === "Track" ? strings.t("spotify.repeatOne")
    : loopName === "Playlist" ? strings.t("spotify.repeatAll") : strings.t("spotify.repeatOff")

  // ------------------------------------------------------------- playback
  function loopNameOf(p) {
    if (!p || !p.loopSupported) return "None"
    if (p.loopState === MprisLoopState.Track) return "Track"
    if (p.loopState === MprisLoopState.Playlist) return "Playlist"
    return "None"
  }

  function loopValue(name) {
    if (name === "Track") return MprisLoopState.Track
    if (name === "Playlist") return MprisLoopState.Playlist
    return MprisLoopState.None
  }

  function playPause() {
    var p = player
    if (!p) return
    if (p.canTogglePlaying) p.togglePlaying()
    else if (p.isPlaying && p.canPause) p.pause()
    else if (!p.isPlaying && p.canPlay) p.play()
  }

  function previous() { if (player && player.canGoPrevious) player.previous() }
  function next() { if (player && player.canGoNext) player.next() }

  function cycleRepeat() {
    if (player && player.canControl && player.loopSupported)
      player.loopState = loopValue(Model.nextLoopName(loopNameOf(player)))
  }

  function toggleShuffle() {
    if (player && player.canControl && player.shuffleSupported)
      player.shuffle = !player.shuffle
  }

  // ------------------------------------------------------------- the app
  property bool launching: false
  property int launchWorkspace: 0
  property double lastKeyAt: 0

  // Workspace 5, or the first one after it with no windows.
  function freeWorkspace() {
    var used = {}
    var list = Hyprland.workspaces ? Hyprland.workspaces.values : []
    for (var i = 0; i < list.length; i++) {
      var w = list[i]
      if (w && w.toplevels && w.toplevels.values.length > 0) used[w.id] = true
    }
    var n = 5
    while (used[n]) n++
    return n
  }

  function spotifyWindowOpen() {
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < list.length; i++) {
      var t = list[i]
      var appId = t && t.wayland ? String(t.wayland.appId || "") : ""
      var cls = t && t.lastIpcObject ? String(t.lastIpcObject["class"] || "") : ""
      if (appId.toLowerCase() === "spotify" || cls.toLowerCase() === "spotify") return true
    }
    return false
  }

  // Start Spotify on a free workspace; `follow` switches there too. The
  // launcher execs the real binary, so the workspace rule lands on its window.
  function launchSpotify(follow) {
    if (!launching) {
      launchWorkspace = freeWorkspace()
      launching = true
      launchGuard.restart()
      Hyprland.dispatch('hl.dsp.exec_cmd("spotify", { workspace = "' + launchWorkspace + ' silent" })')
    }
    if (follow && launchWorkspace > 0)
      Hyprland.dispatch('hl.dsp.focus({ workspace = "' + launchWorkspace + '" })')
  }

  function showApp() {
    if (present && spotifyWindowOpen()) Hyprland.dispatch('hl.dsp.focus({ window = "class:^([Ss]potify)$" })')
    else launchSpotify(true)
  }

  function handleKey() {
    var now = Date.now()
    var doublePress = now - lastKeyAt < 400
    lastKeyAt = doublePress ? 0 : now
    if (doublePress) {
      close()
      showApp()
      return
    }
    if (!present) {
      launchSpotify(false)
      open()
      return
    }
    toggle()
  }

  onPresentChanged: if (present) { launching = false; launchGuard.stop() }

  Timer {
    id: launchGuard
    interval: 20000
    onTriggered: root.launching = false
  }

  GlobalShortcut {
    appid: "x00spotify"
    name: "key"
    description: "Spotify panel (press twice for the app)"
    onPressed: root.handleKey()
  }

  // Position is not pushed by MPRIS; ask for it once a second, only while
  // the panel is open and a track is playing.
  Timer {
    interval: 1000
    repeat: true
    running: root.opened && root.playing
    triggeredOnStart: true
    onTriggered: if (root.player) root.player.positionChanged()
  }

  // ------------------------------------------------------------- bar item
  visible: true
  implicitWidth: barRow.implicitWidth + Style.space(12)
  implicitHeight: bar ? bar.barSize : Style.bar.sizeHorizontal

  Row {
    id: barRow
    anchors.centerIn: parent
    spacing: Style.space(6)

    // Art, or the Spotify mark when there's no art (or Spotify is closed).
    Item {
      id: thumb
      readonly property real size: Math.max(12, root.implicitHeight - Style.space(8))
      width: size
      height: size
      anchors.verticalCenter: parent.verticalCenter

      SizedImage {
        id: thumbArt
        anchors.fill: parent
        crop: true
        url: root.artUrl
        visible: root.artUrl !== "" && status === Image.Ready
      }

      Text {
        anchors.centerIn: parent
        visible: !thumbArt.visible
        textFormat: Text.PlainText
        text: root.gSpotify
        color: root.present ? root.barFg : Qt.darker(root.barFg, 1.6)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    // The song's name only, still: a long one is cut with an ellipsis. The
    // slot is a fixed width, so a new song never resizes the widget and
    // nothing on the bar shifts.
    Text {
      id: labelText
      visible: !root.onVerticalBar && root.hasTrack
      width: root.maxLabelWidth
      horizontalAlignment: Text.AlignLeft
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.title || root.artist
      elide: Text.ElideRight
      maximumLineCount: 1
      color: root.barFg
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.MiddleButton) root.showApp()
      else root.toggle()
    }
    onWheel: function(wheel) {
      if (wheel.angleDelta.y > 0) root.previous()
      else if (wheel.angleDelta.y < 0) root.next()
    }
  }

  // ------------------------------------------------------------- panel
  KeyboardPanel {
    id: panel
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(320))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      // Physical Left is always "previous", even in a right-to-left language.
      LayoutMirroring.enabled: false

      onMoveRequested: function(dx, dy) {
        if (dx < 0) root.previous()
        else if (dx > 0) root.next()
        else if (dy < 0) root.cycleRepeat()
        else if (dy > 0) root.toggleShuffle()
      }
      onActivateRequested: root.present ? root.playPause() : root.launchSpotify(false)
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(10)

        // Album art
        BorderSurface {
          width: parent.width
          height: width
          radius: Style.spacing.labelGap
          color: Style.normalFillFor(root.fg, Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", root.fg, Commons.Color.accent)

          SizedImage {
            id: panelArt
            anchors.fill: parent
            anchors.margins: Style.space(2)
            crop: true
            url: root.artUrl
            visible: root.artUrl !== ""
          }

          Text {
            anchors.centerIn: parent
            visible: !panelArt.visible || panelArt.status !== Image.Ready
            textFormat: Text.PlainText
            text: root.gSpotify
            color: root.fg
            opacity: 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.font.displayLarge
          }
        }

        // Title, artist, album
        Column {
          width: parent.width
          spacing: Style.space(3)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: !root.present
              ? (root.launching ? strings.t("spotify.starting") : strings.t("spotify.notRunning"))
              : (root.title || strings.t("spotify.nothingPlaying"))
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            visible: text !== ""
            textFormat: Text.PlainText
            text: root.artist
            color: Qt.darker(root.fg, 1.3)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            visible: text !== ""
            textFormat: Text.PlainText
            text: root.album
            color: Qt.darker(root.fg, 1.6)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        // Progress; click to seek
        Column {
          id: progress
          width: parent.width
          spacing: Style.space(4)
          visible: root.present && root.player.lengthSupported && root.player.length > 0

          readonly property real length: root.present ? Number(root.player.length) || 0 : 0
          readonly property real position: root.present ? Number(root.player.position) || 0 : 0
          readonly property real fraction: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

          Item {
            width: parent.width
            height: Style.space(10)

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              height: Style.space(4)
              radius: height / 2
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.18)

              Rectangle {
                width: parent.width * progress.fraction
                height: parent.height
                radius: parent.radius
                color: Commons.Color.accent
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.present && root.player.canSeek && root.player.positionSupported
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: function(mouse) {
                root.player.position = progress.length * Math.max(0, Math.min(1, mouse.x / width))
              }
            }
          }

          Item {
            width: parent.width
            height: elapsed.implicitHeight

            Text {
              id: elapsed
              anchors.left: parent.left
              textFormat: Text.PlainText
              text: Model.formatTime(progress.position)
              color: Qt.darker(root.fg, 1.5)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              anchors.right: parent.right
              textFormat: Text.PlainText
              text: Model.formatTime(progress.length)
              color: Qt.darker(root.fg, 1.5)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }

        // Shuffle · previous · play/pause · next · repeat
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(6)
          visible: root.present
          LayoutMirroring.enabled: false
          LayoutMirroring.childrenInherit: true

          Button {
            iconText: root.shuffleOn ? root.gShuffle : root.gShuffleOff
            tooltipText: root.shuffleOn ? strings.t("spotify.shuffleOn") : strings.t("spotify.shuffleOff")
            foreground: root.fg
            selected: root.shuffleOn
            enabled: root.present && root.player.shuffleSupported
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.toggleShuffle()
          }

          Button {
            iconText: root.gPrev
            tooltipText: strings.t("spotify.previous")
            foreground: root.fg
            enabled: root.present && root.player.canGoPrevious
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.previous()
          }

          Button {
            iconText: root.playing ? root.gPause : root.gPlay
            tooltipText: strings.t("spotify.playPause")
            foreground: root.fg
            horizontalPadding: Style.spacing.panelGap
            iconSize: Style.font.iconLarge
            enabled: root.present
            onClicked: root.playPause()
          }

          Button {
            iconText: root.gNext
            tooltipText: strings.t("spotify.next")
            foreground: root.fg
            enabled: root.present && root.player.canGoNext
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.next()
          }

          Button {
            iconText: root.repeatGlyph
            tooltipText: root.repeatLabel
            foreground: root.fg
            selected: root.loopName !== "None"
            enabled: root.present && root.player.loopSupported
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.cycleRepeat()
          }
        }

        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: root.present ? strings.t("spotify.keyHints") : strings.t("spotify.startHint")
          color: Qt.darker(root.fg, 1.7)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
