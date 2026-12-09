import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ImagePickerModel.js" as ImagePickerModel

Item {
  id: root

  // Injected by omarchy-shell; defaults to the session OMARCHY_PATH.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property string stateHome: Quickshell.env("HOME") + "/.local/state"
  property string userThemesPath: Quickshell.env("HOME") + "/.config/omarchy/themes"
  property string imageDirs: Quickshell.env("OMARCHY_IMAGE_SELECTOR_DIRS") || Quickshell.env("OMARCHY_IMAGE_SELECTOR_DIR") || Quickshell.env("OMARCHY_STOCK_BACKGROUNDS_DIR") || (stateHome + "/omarchy/current/theme/backgrounds")
  property string imageRows: ""
  property string loadedImageRows: ""
  property string selectionFile: Quickshell.env("OMARCHY_IMAGE_SELECTOR_SELECTION_FILE") || Quickshell.env("OMARCHY_BACKGROUND_SELECTION_FILE")
  property string selectedImage: Quickshell.env("OMARCHY_IMAGE_SELECTOR_SELECTED")
  property int selectedIndex: 0
  property bool imagesLoaded: false
  property bool opened: false
  property bool showLabels: false
  property bool filterable: false
  property bool layoutSettled: false
  property bool neighborImagesEnabled: false
  property int renderedFrames: 0
  property bool requestActive: false
  property int requestSerial: 0
  property int applySerial: 0
  property string doneFile: ""
  property string filterText: ""
  property var doneFilesToRelease: []
  // Themes and backgrounds open from rows the shell already holds, so the
  // picker shows without waiting on a directory scan; each open refreshes them
  // behind it.
  property string themeRows: ""
  property bool themeMode: false
  property bool themeOpenPending: false
  property string backgroundRows: ""
  property bool backgroundMode: false
  property bool backgroundOpenPending: false
  property int backgroundRowsGeneration: 0
  property string currentBackgroundPath: ""
  property string initialBackgroundSelection: ""
  property var extraThemeNames: []
  property var stockThemeNames: []
  property bool stockThemesKnown: false
  property bool awaitingDeleteRefresh: false
  property string pendingDeleteTheme: ""
  property string deleteSelectionPath: ""
  property bool deleteConfirmOpen: false
  // x00: favourites in the background picker (double-click the desktop).
  // A heart on each wallpaper (click it, or press H) keeps it in
  // ~/Pictures/Wallhaven/Favorites through x00-wall-fav; the Favorites button
  // (or F) shows only those. Themes and other image pickers are unchanged.
  // 4.6 opens backgrounds from cached rows (backgroundMode); the dir check
  // still covers omarchy-theme-bg-switcher run from a terminal.
  readonly property string favDir: Quickshell.env("HOME") + "/Pictures/Wallhaven/Favorites"
  readonly property string favScript: Quickshell.env("HOME") + "/.local/bin/x00-wall-fav"
  readonly property bool x00Backgrounds: !themeMode && (backgroundMode || String(imageDirs).indexOf("/omarchy/current/theme/backgrounds") !== -1)
  property bool favView: false
  property bool favLoaded: false
  property var favPaths: ({})
  property bool favEmptyHint: false
  property var x00SelectedHeart: null
  // x00: wallhaven tags of the selected wallpaper, shown under the picker.
  // Click a tag to block it (x00-wall stops picking wallpapers with it),
  // click again to unblock; B lists every blocked tag. D dislikes the
  // selected wallpaper: it never comes back (a new one comes if it was
  // current), and its tags stay up so you can block the ones you mean.
  readonly property string tagScript: Quickshell.env("HOME") + "/.local/bin/x00-wall-tags"
  property var tagInfo: ({ id: null, tags: [] })
  property bool tagsLoading: false
  property bool blockedView: false
  property var x00Prefs: null
  property var dislikedPaths: ({})
  property string x00Hint: ""
  readonly property int x00TagAreaHeight: 150
  // Bound to the central [image-picker] section in shell.toml via Commons.Color.qml.
  // `dimColor` tints unselected slices and text outlines against the desktop
  // behind the picker; it intentionally tracks the foundational background,
  // not a surface role.
  property color dimColor: Commons.Color.background
  property color foreground: Commons.Color.imagePicker.text
  property color selectedBorder: Commons.Color.imagePicker.selectedBorder
  property color unselectedBorder: Commons.Color.imagePicker.unselectedBorder
  property int expandedWidth: 768
  property int expandedHeight: 475
  property int sliceWidth: 108
  property int sliceHeight: 432
  property int sliceSpacing: -30
  property int skewOffset: 28
  // x00: room for the Wallpapers | Favorites row and the tags under it.
  property int bottomChromeHeight: (showLabels ? (filterable ? 104 : 74) : (filterable ? 60 : 30)) + (x00Backgrounds ? 64 + x00TagAreaHeight : 0)
  // Render only what fits on this display, plus one prefetch slice per side.
  readonly property int previewRadius: Math.max(1, Math.min(16, Math.ceil((panel.width - expandedWidth) / (2 * (sliceWidth + sliceSpacing))) + 1))
  onPreviewRadiusChanged: updateVisibleItems()

  property var scrubAnchor: null

  onOpenedChanged: {
    disarmPointer()
    if (!opened) { layoutSettled = false; renderedFrames = 0; deleteConfirmOpen = false; pendingDeleteTheme = ""; deleteSelectionPath = ""; awaitingDeleteRefresh = false }
  }
  onDeleteConfirmOpenChanged: disarmPointer()

  PointerMoveGate {
    id: pointerGate
  }

  PreviewHold {
    id: previewHold
    active: root.opened
    // Release delegates and reset decode ordering once the grace period ends.
    onHeldChanged: {
      if (!held) root.neighborImagesEnabled = false
      root.updateVisibleItems()
      if (held) Qt.callLater(root.enableNeighborsWhenReady)
    }
  }

  function scriptPath(name) {
    return omarchyPath + "/shell/plugins/image-picker/" + name
  }

  function focusPicker() {
    if (root.opened && root.imagesLoaded && root.layoutSettled)
      carousel.forceActiveFocus()
  }

  function revealWhenSettled(serial) {
    Qt.callLater(function() {
      if (serial === root.requestSerial) root.maybeReveal()
    })
  }

  // The card renders at opacity 0 until every visible preview has decoded
  // and its masked layers have presented, so the picker lands in one
  // complete frame instead of flashing its images in as each asynchronous
  // decode and layer upload finishes.
  function allPreviewsSettled() {
    if (!opened || !imagesLoaded || layoutSettled || imageArray.length === 0 || imageCards.count === 0) return false
    for (var i = 0; i < imageCards.count; i++) {
      var item = imageCards.itemAt(i)
      if (!item || !item.previewSettled) return false
    }
    return true
  }

  function settleReveal() {
    if (!opened || !imagesLoaded || layoutSettled || imageArray.length === 0) return
    layoutSettled = true
    focusPicker()
  }

  function maybeReveal() {
    if (!allPreviewsSettled() || renderedFrames < 2) return
    // Confirm on the next tick: delegates inserted later in the same window
    // sync must not pop in after an early all-ready reading.
    Qt.callLater(function() {
      if (root.allPreviewsSettled() && root.renderedFrames >= 2) root.settleReveal()
    })
  }

  function currentPath() {
    if (imageArray.length === 0 || !itemMatches(selectedIndex)) return ""
    return imageArray[selectedIndex].filePath
  }

  function nameForPath(path) {
    return ImagePickerModel.nameForPath(path)
  }

  function labelForPath(path) {
    return ImagePickerModel.labelForPath(path)
  }

  function currentLabel() {
    var path = currentPath()
    if (!path) return filterText ? Commons.I18n.t("common.noMatches") : ""

    return labelForPath(path)
  }

  function itemMatches(index) {
    return ImagePickerModel.itemMatches(imageArray, index, filterText)
  }

  function firstMatchingIndex() {
    return ImagePickerModel.firstMatchingIndex(imageArray, filterText)
  }

  function disarmPointer() {
    pointerGate.reset()
    scrubAnchor = null
  }

  function select(index, immediate) {
    if (imageArray.length === 0) return
    if (index < 0) index = 0
    else if (index >= imageArray.length) index = imageArray.length - 1
    if (!itemMatches(index)) return
    if (index === selectedIndex && immediate !== true) return

    selectedIndex = index
  }

  function selectFromKeyboard(direction) {
    disarmPointer()
    selectAdjacent(direction)
  }

  // x00: is a scrubBand point over the selected card's heart?
  function x00OverHeart(pos) {
    var h = x00SelectedHeart
    if (!h || !h.visible) return false
    var p = h.mapFromItem(scrubBand, pos.x, pos.y)
    return p.x >= 0 && p.y >= 0 && p.x <= h.width && p.y <= h.height
  }

  function handlePointerMove(pos) {
    if (matchingImageIndices.length === 0 || !pointerGate.moved(scrubBand, pos)) return
    // x00: resting on the heart never scrubs the selection away from it.
    if (x00OverHeart(pos)) return

    var readingX = carousel.mirrored ? scrubBand.width - pos.x : pos.x
    var currentPos = matchingImageIndices.indexOf(selectedIndex)
    if (!scrubAnchor) {
      scrubAnchor = ImagePickerModel.createScrubAnchor(matchingImageIndices.length, currentPos, readingX, scrubBand.width)
    }

    select(matchingImageIndices[ImagePickerModel.scrubPosition(matchingImageIndices.length, currentPos, scrubAnchor, readingX)])
  }

  function selectAdjacent(direction) {
    var count = imageArray.length
    if (count === 0) return

    var index = selectedIndex
    for (var i = 0; i < count; i++) {
      index = (index + direction + count) % count
      if (itemMatches(index)) {
        select(index)
        return
      }
    }
  }

  function updateFilter(nextFilterText) {
    disarmPointer()
    filterText = nextFilterText

    if (!itemMatches(selectedIndex)) {
      var first = ImagePickerModel.nextSelectedIndexForFilter(imageArray, selectedIndex, filterText)
      if (first >= 0) selectedIndex = first
    }
  }

  function releaseNextDoneFile() {
    if (releaseProc.running || doneFilesToRelease.length === 0) return

    var path = doneFilesToRelease.shift()
    releaseProc.command = ["bash", "-c", ": > " + Util.shellQuote(path)]
    releaseProc.running = true
  }

  function finishDoneFile(path) {
    if (!path) return
    doneFilesToRelease.push(path)
    releaseNextDoneFile()
  }

  function applySelected() {
    if (themeMode && (deleteThemeProc.running || awaitingDeleteRefresh)) return
    var path = currentPath()
    if (x00Backgrounds && dislikedPaths[path]) { x00Say("Disliked: pick another one"); return } // x00

    if (themeMode) {
      themeMode = false
      root.opened = false
      if (path) Util.execArgv(["omarchy-theme-set", nameForPath(path)])
      return
    }

    if (backgroundMode) {
      backgroundMode = false
      root.opened = false
      if (path) {
        root.currentBackgroundPath = path
        Util.execArgv(["omarchy-theme-bg-set", path])
      }
      return
    }

    if (!path || !selectionFile) {
      cancel()
      return
    }

    var activeSelectionFile = selectionFile
    var activeDoneFile = doneFile
    applySerial = requestSerial
    requestActive = false
    selectionFile = ""
    doneFile = ""

    applyProc.command = ["bash", "-c", "printf '%s\\n' " + Util.shellQuote(path) + " > " + Util.shellQuote(activeSelectionFile) + "; : > " + Util.shellQuote(activeDoneFile)]
    applyProc.running = true
  }

  function cancel() {
    themeOpenPending = false
    backgroundOpenPending = false

    if (requestActive)
      finishDoneFile(doneFile)

    requestActive = false
    selectionFile = ""
    doneFile = ""
    root.opened = false
  }

  function closeSelector(nextDoneFile) {
    requestSerial += 1
    themeOpenPending = false
    backgroundOpenPending = false

    if (requestActive)
      finishDoneFile(doneFile)

    if (nextDoneFile && nextDoneFile !== doneFile)
      finishDoneFile(nextDoneFile)

    requestActive = false
    selectionFile = ""
    doneFile = ""
    filterText = ""
    root.opened = false
  }

  function loadRows(rows, reveal) {
    var newImages = ImagePickerModel.loadRows(rows)

    // x00: no favourites (left): back to the wallpapers, saying how to add one.
    if (favView && newImages.length === 0) {
      favView = false
      favEmptyHint = true
      favHintTimer.restart()
      if (!favLoaded && imageArray.length > 0) return
      x00ShowWallpapers()
      return
    }
    favLoaded = favView

    root.loadedImageRows = rows
    var nextIndex = root.indexForSelectedImage(newImages)
    root.selectedIndex = ImagePickerModel.nextSelectedIndexForFilter(newImages, nextIndex, root.filterText)
    root.neighborImagesEnabled = false
    root.imageArray = newImages
    root.imagesLoaded = true
    if (root.backgroundMode && !root.initialBackgroundSelection)
      root.initialBackgroundSelection = root.currentPath()
    Qt.callLater(root.enableNeighborsWhenReady)
    root.refreshFavs() // x00

    if (reveal !== false) {
      root.opened = true
      root.revealWhenSettled(root.requestSerial)
    }
  }

  function openSelector(nextImageDirs, nextImageRows, nextSelectedImage, nextSelectionFile, nextDoneFile, nextShowLabels, nextFilterable) {
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
    deleteSelectionPath = ""
    awaitingDeleteRefresh = false
    if (requestActive && doneFile && doneFile !== nextDoneFile)
      finishDoneFile(doneFile)

    requestSerial += 1
    themeMode = false
    themeOpenPending = false
    backgroundMode = false
    backgroundOpenPending = false
    // x00: every open starts on the wallpapers; hearts are re-read once the
    // caller has set backgroundMode (openBackgroundRows does it after this).
    favView = false
    favLoaded = false
    favEmptyHint = false
    blockedView = false
    x00Hint = ""
    tagInfo = ({ id: null, tags: [] })
    Qt.callLater(root.refreshFavs)
    Qt.callLater(root.refreshTags)
    prefsProc.running = true

    imageDirs = nextImageDirs
    imageRows = nextImageRows
    selectedImage = nextSelectedImage
    selectionFile = nextSelectionFile
    doneFile = nextDoneFile
    requestActive = !!doneFile
    showLabels = nextShowLabels === true || nextShowLabels === "true"
    filterable = nextFilterable === true || nextFilterable === "true"
    filterText = ""
    layoutSettled = false
    disarmPointer()

    if (imageRows && imageRows === loadedImageRows && imageArray.length > 0) {
      root.select(root.selectedImageIndex(), true)
      imagesLoaded = true
      opened = true
      root.revealWhenSettled(requestSerial)
      return
    }

    if (imageRows) {
      var rowsToLoad = imageRows
      var rowsSerial = requestSerial
      imageArray = []
      selectedIndex = 0
      imagesLoaded = true
      opened = true
      Qt.callLater(function() {
        if (rowsSerial === root.requestSerial)
          root.loadRows(rowsToLoad, true)
      })
      return
    }

    imageArray = []
    selectedIndex = 0
    imagesLoaded = false
    opened = false
    startImageScan(requestSerial, imageDirs)
  }

  // x00: favourites.
  function isFav(path) {
    return !!path && favPaths[path] === true
  }

  function refreshFavs() {
    if (!x00Backgrounds || imageArray.length === 0) { favPaths = ({}); return }
    if (favStatusProc.running) { favStatusProc.queued = true; return }
    var cmd = [favScript, "status"]
    for (var i = 0; i < imageArray.length; i++) cmd.push(imageArray[i].filePath)
    favStatusProc.command = cmd
    favStatusProc.running = true
  }

  function toggleFav(path) {
    if (!x00Backgrounds || !path || favToggleProc.running) return
    favToggleProc.path = path
    favToggleProc.command = [favScript, "toggle", path]
    favToggleProc.running = true
  }

  function setFavView(on) {
    if (!x00Backgrounds || on === favView) return
    disarmPointer()
    favView = on
    favEmptyHint = false
    if (on) startImageScan(requestSerial, favDir)
    else x00ShowWallpapers()
  }

  // Back from Favorites: the cached background rows (4.6), else a rescan.
  function x00ShowWallpapers() {
    if (backgroundMode && backgroundRows) {
      selectedImage = currentBackgroundPath || selectedImage
      imageRows = backgroundRows
      loadRows(backgroundRows, false)
    } else {
      startImageScan(requestSerial, imageDirs)
    }
  }

  // x00: tags, creators, favourites and dislikes (x00-wall-tags).
  function x00Say(text) {
    x00Hint = text
    x00HintTimer.restart()
  }

  function refreshTags() {
    if (!x00Backgrounds || !opened) return
    tagTimer.restart()
  }

  // One change at a time, through x00-wall-tags; then re-read the chips.
  function x00Run(argv, said) {
    if (tagEditProc.running) return
    tagEditProc.said = said
    tagEditProc.command = [tagScript].concat(argv)
    tagEditProc.running = true
  }

  // Tag chip: left click blocks / unblocks, right click favours / unfavours,
  // Shift+click or middle click blocks its keyword ("Rapi (Nikke)" -> every
  // Nikke tag). A chip already blocked by a keyword clears that keyword.
  function tagClicked(tag, button, modifiers) {
    if (!tag) return
    var id = String(tag.id), name = String(tag.name)
    if (tag.state === "word") return x00Run(["word", "clear", tag.word], "Keyword unblocked: " + tag.word)
    if (button === Qt.MiddleButton || (button === Qt.LeftButton && (modifiers & Qt.ShiftModifier)))
      return x00Run(["tag", "word", id, name], "Keyword blocked from: " + name)
    if (button === Qt.RightButton)
      return tag.state === "liked" ? x00Run(["tag", "clear", id, name], "Not a favourite: " + name)
                                   : x00Run(["tag", "like", id, name], "Favourite: " + name)
    return tag.state === "blocked" ? x00Run(["tag", "clear", id, name], "Unblocked: " + name)
                                   : x00Run(["tag", "block", id, name], "Blocked: " + name)
  }

  function userClicked(user, button) {
    if (!user) return
    var n = String(user.name)
    if (button === Qt.RightButton)
      return user.state === "liked" ? x00Run(["user", "clear", n], "Not a favourite: " + n)
                                    : x00Run(["user", "like", n], "Favourite creator: " + n)
    return user.state === "blocked" ? x00Run(["user", "clear", n], "Unblocked creator: " + n)
                                    : x00Run(["user", "block", n], "Blocked creator: " + n)
  }

  // "My tags" chip: any click removes it from your list.
  function prefClicked(chip) {
    if (!chip) return
    if (chip.kind === "word") x00Run(["word", "clear", chip.name], "Keyword unblocked: " + chip.name)
    else if (chip.kind === "user") x00Run(["user", "clear", chip.name], "Removed: " + chip.name)
    else x00Run(["tag", "clear", String(chip.id), chip.name], "Removed: " + chip.name)
  }

  function setBlockedView(on) {
    blockedView = on
    if (on) { prefsProc.running = false; prefsProc.running = true }
  }

  function dislikeSelected() {
    var path = currentPath()
    if (!x00Backgrounds || !path || dislikeProc.running) return
    if (dislikedPaths[path]) { x00Say("Already disliked"); return }
    if (!tagInfo.id) { x00Say("Only wallhaven wallpapers can be disliked"); return }
    dislikeProc.path = path
    dislikeProc.command = [tagScript, "dislike", path]
    dislikeProc.running = true
  }

  // Chips for "My tags": blocked first, then favourites.
  readonly property var prefChips: {
    var p = x00Prefs, out = []
    if (!p) return out
    ;(p.blockWords || []).forEach(function(w) { out.push({ kind: "word", name: w, state: "word", label: w + "*" }) })
    ;(p.blockUsers || []).forEach(function(u) { out.push({ kind: "user", name: u, state: "blocked", label: "\u{F0004} " + u }) })
    ;(p.blockTags || []).forEach(function(t) { out.push({ kind: "tag", id: t.id, name: t.name, state: "blocked", label: t.name }) })
    ;(p.likeUsers || []).forEach(function(u) { out.push({ kind: "user", name: u, state: "liked", label: "\u{F0004} " + u }) })
    ;(p.likeTags || []).forEach(function(t) { out.push({ kind: "tag", id: t.id, name: t.name, state: "liked", label: t.name }) })
    return out
  }
  readonly property int blockedCount: x00Prefs ? (x00Prefs.blockWords || []).length + (x00Prefs.blockUsers || []).length + (x00Prefs.blockTags || []).length : 0
  readonly property int likedCount: x00Prefs ? (x00Prefs.likeUsers || []).length + (x00Prefs.likeTags || []).length : 0

  Timer {
    id: tagTimer
    interval: 180
    onTriggered: {
      var path = root.currentPath()
      if (!path) { root.tagInfo = ({ id: null, tags: [] }); return }
      tagProc.running = false
      tagProc.path = path
      tagProc.command = [root.tagScript, "show", path]
      root.tagsLoading = true
      tagProc.running = true
    }
  }

  Process {
    id: tagProc
    property string path: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.tagsLoading = false
        if (tagProc.path !== root.currentPath()) return
        try {
          var info = JSON.parse(String(text || "{}"))
          if (!info || !Array.isArray(info.tags)) info = { id: null, tags: [] }
          root.tagInfo = info
          if (info.disliked) { var d = Object.assign({}, root.dislikedPaths); d[tagProc.path] = true; root.dislikedPaths = d }
        } catch (e) {
          root.tagInfo = ({ id: null, tags: [] })
        }
      }
    }
  }

  Process {
    id: tagEditProc
    property string said: ""
    onExited: function(code) {
      if (code === 0) root.x00Say(said)
      else root.x00Say("Couldn't change that")
      prefsProc.running = false; prefsProc.running = true
      root.refreshTags()
    }
  }

  Process {
    id: prefsProc
    command: [root.tagScript, "prefs"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try { var p = JSON.parse(String(text || "{}")); root.x00Prefs = p && typeof p === "object" ? p : null }
        catch (e) { root.x00Prefs = null }
      }
    }
  }

  Process {
    id: dislikeProc
    property string path: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var result = String(text || "").trim()
        if (result !== "disliked" && result !== "replacing") return
        var d = Object.assign({}, root.dislikedPaths)
        d[dislikeProc.path] = true
        root.dislikedPaths = d
        root.tagInfo = Object.assign({}, root.tagInfo, { disliked: true })
        root.x00Say(result === "replacing"
          ? "Disliked: a new wallpaper is on its way. Block any tags you don't want"
          : "Disliked: it won't come back. Block any tags you don't want")
      }
    }
  }

  Timer {
    id: x00HintTimer
    interval: 3600
    onTriggered: root.x00Hint = ""
  }

  Timer {
    id: favHintTimer
    interval: 2600
    onTriggered: root.favEmptyHint = false
  }

  Process {
    id: favStatusProc
    property bool queued: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var next = ({})
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) if (lines[i]) next[lines[i]] = true
        root.favPaths = next
      }
    }
    onExited: if (queued) { queued = false; root.refreshFavs() }
  }

  Process {
    id: favToggleProc
    property string path: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var result = String(text || "").trim()
        var next = Object.assign({}, root.favPaths)
        if (result === "added") next[favToggleProc.path] = true
        else if (result === "removed") delete next[favToggleProc.path]
        root.favPaths = next
        // Un-hearted inside Favorites: it leaves the list.
        if (result === "removed" && root.favView) root.startImageScan(root.requestSerial, root.favDir)
      }
    }
  }

  property var imageArray: []
  onImageArrayChanged: disarmPointer()
  readonly property var matchingImageIndices: ImagePickerModel.matchingIndices(imageArray, filterText)
  onMatchingImageIndicesChanged: updateVisibleItems()
  onSelectedIndexChanged: {
    refreshTags() // x00
    updateVisibleItems()
    introPrepareTimer.restart()
  }
  onThemeModeChanged: if (themeMode) introPrepareTimer.restart()

  Timer {
    id: introPrepareTimer
    interval: 75
    onTriggered: {
      if (root.opened && root.themeMode && !introPrepare.running) {
        introPrepare.theme = root.nameForPath(root.currentPath())
        introPrepare.command = ["omarchy-theme-bg-boot-intro", "--prepare-theme", root.nameForPath(root.currentPath())]
        introPrepare.running = true
      }
    }
  }

  Process {
    id: introPrepare
    property string theme: ""
    onExited: if (root.opened && root.themeMode && theme !== root.nameForPath(root.currentPath())) introPrepareTimer.restart()
  }

  function updateVisibleItems() {
    var window = previewHold.held ? ImagePickerModel.visibleWindow(matchingImageIndices, selectedIndex, previewRadius) : []
    ImagePickerModel.syncWindow(visibleImages, window)
  }

  function enableNeighborsWhenReady() {
    for (var i = 0; i < imageCards.count; i++) {
      var item = imageCards.itemAt(i)
      if (item && item.selected && item.previewReady) neighborImagesEnabled = true
    }
  }

  ListModel { id: visibleImages }


  function currentThemePreview() {
    var name = String(themeNameFile.text() || "").trim()
    var images = ImagePickerModel.loadRows(themeRows)
    for (var i = 0; i < images.length; i++) {
      if (nameForPath(images[i].filePath) === name) return images[i].filePath
    }
    return ""
  }

  function openThemes() {
    if (themeRows) {
      openThemeRows()
    } else {
      // First open before theme rows have been loaded.
      closeSelector("")
      themeOpenPending = true
    }
    refreshThemeRows()
    refreshExtraThemes()
    refreshStockThemes()
  }

  function openThemeRows() {
    openSelector("", themeRows, currentThemePreview(), "", "", true, true)
    themeMode = true
  }

  function openBackgrounds() {
    if (backgroundRows) {
      openBackgroundRows()
    } else {
      closeSelector("")
      backgroundOpenPending = true
    }
    refreshCurrentBackground()
    refreshBackgroundRows()
  }

  function openBackgroundRows() {
    openSelector("", backgroundRows, currentBackgroundPath, "", "", false, false)
    backgroundMode = true
    // x00: the cached-rows open reveals without loadRows; read the hearts.
    refreshFavs()
    initialBackgroundSelection = currentPath()
  }

  function refreshBackgroundRows() {
    if (backgroundRowsProc.running) { backgroundRowsProc.queued = true; return }
    backgroundRowsProc.activeGeneration = root.backgroundRowsGeneration
    backgroundRowsProc.running = true
  }

  function refreshCurrentBackground() {
    if (currentBackgroundProc.running) { currentBackgroundProc.queued = true; return }
    currentBackgroundProc.activeGeneration = root.backgroundRowsGeneration
    currentBackgroundProc.running = true
  }

  function updateBackgroundRows(rows) {
    var changed = rows !== backgroundRows
    backgroundRows = rows

    if (backgroundOpenPending) {
      backgroundOpenPending = false
      if (rows) {
        openBackgroundRows()
      } else {
        Util.execDetached("omarchy-notification-send \"$(omarchy-i18n theme.noBackground)\" -t 2000")
      }
    } else if (changed && backgroundMode && opened && !favView) { // x00: keep the Favorites view
      if (rows) {
        selectedImage = (initialBackgroundSelection ? currentPath() : "") || currentBackgroundPath
        imageRows = rows
        loadRows(rows, false)
      } else {
        backgroundMode = false
        root.opened = false
        Util.execDetached("omarchy-notification-send \"$(omarchy-i18n theme.noBackground)\" -t 2000")
      }
    }
  }

  // A refresh asked mid-refresh (a deletion finishing behind the open-time
  // one) queues a second pass instead of leaving the list stale.
  function refreshThemeRows() {
    if (themeRowsProc.running) { themeRowsProc.queued = true; return }
    themeRowsProc.running = true
  }

  function refreshExtraThemes() {
    if (extraThemesProc.running) { extraThemesProc.queued = true; return }
    extraThemesProc.running = true
  }

  function refreshStockThemes() {
    if (!stockThemesProc.running) stockThemesProc.running = true
  }

  function selectedThemeName() {
    return nameForPath(currentPath())
  }

  function canDeleteSelectedTheme() {
    return themeMode && !deleteThemeProc.running && !awaitingDeleteRefresh && stockThemesKnown && ImagePickerModel.canDeleteTheme(selectedThemeName(), extraThemeNames, stockThemeNames)
  }

  function requestDeleteSelectedTheme() {
    if (!canDeleteSelectedTheme()) return
    pendingDeleteTheme = selectedThemeName()
    deleteConfirm.selectedIndex = 1
    deleteConfirmOpen = true
  }

  function cancelDeleteTheme() {
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
  }

  // Removal itself is omarchy-theme-remove's job (including its guards and
  // notification); the picker only refreshes its rows once it finishes.
  function confirmDeleteTheme() {
    var name = pendingDeleteTheme
    deleteConfirmOpen = false
    pendingDeleteTheme = ""
    if (!name || deleteThemeProc.running) return
    // Keep the user's place in the list once the deleted theme is gone.
    if (name === selectedThemeName()) deleteSelectionPath = ImagePickerModel.replacementSelectionPath(imageArray, selectedIndex, filterText)
    deleteThemeProc.command = ["omarchy-theme-remove", name]
    deleteThemeProc.running = true
  }

  function updateThemeRows(rows) {
    var changed = rows !== themeRows
    themeRows = rows

    if (themeOpenPending) {
      themeOpenPending = false
      if (rows) openThemeRows()
    } else if (changed && rows && themeMode && opened) {
      // A theme was added or removed since the rows were last read. Keep the
      // user's place in the carousel rather than jumping back to the current;
      // a just-deleted selection lands on the theme before it.
      selectedImage = deleteSelectionPath || currentPath() || currentThemePreview()
      deleteSelectionPath = ""
      awaitingDeleteRefresh = false
      imageRows = rows
      loadRows(rows, false)
    }
  }

  FileView {
    id: themeNameFile
    path: root.stateHome + "/omarchy/current/theme.name"
    watchChanges: true
    onFileChanged: {
      reload()
      root.backgroundRowsGeneration += 1
      root.backgroundRows = ""
      root.currentBackgroundPath = ""
      root.initialBackgroundSelection = ""
      if (root.backgroundOpenPending || (root.opened && root.backgroundMode)) {
        root.refreshBackgroundRows()
        root.refreshCurrentBackground()
      }
    }
  }

  Process {
    id: backgroundRowsProc
    property bool queued: false
    property int activeGeneration: 0
    command: [root.omarchyPath + "/bin/omarchy-theme-bg-switcher", "--print-rows"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (backgroundRowsProc.activeGeneration !== root.backgroundRowsGeneration) return
        root.updateBackgroundRows(String(text || "").trim())
      }
    }
    onExited: {
      if (queued) {
        queued = false
        activeGeneration = root.backgroundRowsGeneration
        running = true
      }
    }
  }

  Process {
    id: currentBackgroundProc
    property bool queued: false
    property int activeGeneration: 0
    command: ["readlink", "-f", root.stateHome + "/omarchy/current/background"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (currentBackgroundProc.activeGeneration !== root.backgroundRowsGeneration) return
        var resolved = String(text || "").trim()
        if (!resolved) return
        root.currentBackgroundPath = resolved
        // If an external command (e.g. omarchy-theme-bg-next) changed the
        // wallpaper before this open, move the highlight to the current one as
        // long as the user hasn't navigated away from the initial selection.
        if (root.opened && root.backgroundMode && resolved !== root.selectedImage && root.currentPath() === root.initialBackgroundSelection) {
          root.selectedImage = resolved
          root.select(root.selectedImageIndex(), true)
          root.initialBackgroundSelection = root.currentPath()
        }
      }
    }
    onExited: {
      if (queued) {
        queued = false
        activeGeneration = root.backgroundRowsGeneration
        running = true
      }
    }
  }

  Process {
    id: themeRowsProc
    property bool queued: false
    command: [root.omarchyPath + "/bin/omarchy-theme-switcher", "--print-rows"]
    stdout: StdioCollector {
      onStreamFinished: root.updateThemeRows(String(text || "").trim())
    }
    onExited: {
      if (queued) {
        queued = false
        running = true
      }
    }
  }

  // The same listing omarchy-theme-remove offers interactively: real
  // directories under the user themes path, never symlinked working copies.
  Process {
    id: extraThemesProc
    property bool queued: false
    command: ["find", root.userThemesPath, "-mindepth", "1", "-maxdepth", "1", "-type", "d", "!", "-xtype", "l", "-printf", "%f\n"]
    stdout: StdioCollector {
      onStreamFinished: root.extraThemeNames = ImagePickerModel.parseThemeNames(String(text || ""))
    }
    onExited: {
      if (queued) {
        queued = false
        running = true
      }
    }
  }

  Process {
    id: stockThemesProc
    command: ["find", root.omarchyPath + "/themes", "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-printf", "%f\n"]
    stdout: StdioCollector {
      onStreamFinished: root.stockThemeNames = ImagePickerModel.parseThemeNames(String(text || ""))
    }
    // Until this lands, stockThemeNames is empty and an override would look
    // deletable: deletion stays disabled unless the listing succeeded.
    onExited: function(exitCode) { if (exitCode === 0) root.stockThemesKnown = true }
  }

  Process {
    id: deleteThemeProc
    onExited: function(exitCode) {
      if (exitCode === 0) root.awaitingDeleteRefresh = true
      else root.deleteSelectionPath = ""
      root.refreshExtraThemes()
      root.refreshThemeRows()
    }
  }

  function startImageScan(serial, dirs) {
    if (loadImagesProc.running) {
      loadImagesProc.queuedSerial = serial
      loadImagesProc.queuedDirs = dirs
      return
    }

    loadImagesProc.activeSerial = serial
    loadImagesProc.queuedSerial = 0
    loadImagesProc.queuedDirs = ""
    loadImagesProc.command = [root.scriptPath("list.sh"), dirs]
    loadImagesProc.running = true
  }

  function indexForSelectedImage(images) {
    return ImagePickerModel.indexForSelectedImage(images, selectedImage)
  }

  function selectedImageIndex() {
    return indexForSelectedImage(imageArray)
  }

  Process {
    id: loadImagesProc
    property int activeSerial: 0
    property int queuedSerial: 0
    property string queuedDirs: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (loadImagesProc.activeSerial === root.requestSerial)
          root.loadRows(String(text || ""), true)
      }
    }
    onExited: {
      var serial = queuedSerial
      var dirs = queuedDirs
      activeSerial = 0
      queuedSerial = 0
      queuedDirs = ""
      if (serial > 0 && serial === root.requestSerial)
        root.startImageScan(serial, dirs)
    }
  }

  // Lifecycle hooks invoked by omarchy-shell summon/hide. shell.summon(id,
  // payloadJson) hands the JSON to open() here; shell.hide(id) calls close().
  // The shell host owns the stable `image-selector` IPC target and forwards
  // those lower-level positional calls here.
  function open(payload) {
    var args = {}
    if (payload) {
      try { args = JSON.parse(payload) || {} } catch (e) { args = {} }
    }
    if (args.source === "themes") {
      openThemes()
      return
    }
    if (args.source === "backgrounds") {
      openBackgrounds()
      return
    }
    var dirs = String(args.imageDirs || imageDirs)
    var rows = String(args.imageRows || "")
    var sel = String(args.selectedImage || selectedImage)
    var selFile = String(args.selectionFile || "")
    var doneF = String(args.doneFile || "")
    var labels = args.showLabels === true || args.showLabels === "true"
    var filter = args.filterable === true || args.filterable === "true"
    openSelector(dirs, rows, sel, selFile, doneF, labels, filter)
  }

  function close() {
    cancel()
  }

  function preloadRows(nextImageRows, nextSelectedImage, nextShowLabels, nextFilterable) {
    // Theme/background set hooks can warm selector rows after a picker was
    // dismissed. Ignore those preloads while a user-visible request is open;
    // otherwise the preload resets layoutSettled without revealing again,
    // leaving the picker invisible behind its own open overlay.
    if (opened || requestActive) return

    requestSerial += 1
    imageRows = nextImageRows
    selectedImage = nextSelectedImage
    showLabels = nextShowLabels === true || nextShowLabels === "true"
    filterable = nextFilterable === true || nextFilterable === "true"
    filterText = ""
    layoutSettled = false
    disarmPointer()

    if (imageRows && imageRows === loadedImageRows && imageArray.length > 0) {
      selectedIndex = selectedImageIndex()
      imagesLoaded = true
      previewHold.warm()
    } else if (imageRows) {
      loadRows(imageRows, false)
      previewHold.warm()
    }
  }

  Process {
    id: applyProc
    onExited: {
      if (root.applySerial === root.requestSerial)
        root.opened = false
    }
  }

  Process {
    id: releaseProc
    onExited: root.releaseNextDoneFile()
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    shownKeyboardFocus: root.imagesLoaded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-image-selector"

    MouseArea {
      anchors.fill: parent
      enabled: root.opened && root.imagesLoaded
      onClicked: root.cancel()
    }

    // Count presented frames while the card pre-renders below; two frames
    // prove its masked layers uploaded on this fresh surface.
    FrameAnimation {
      running: root.opened && !root.layoutSettled && root.renderedFrames < 2
      onTriggered: {
        root.renderedFrames += 1
        root.maybeReveal()
      }
    }

    // A preview stuck decoding (slow disk, huge original) must not hold an
    // invisible picker with the keyboard grabbed: reveal anyway shortly.
    Timer {
      interval: 400
      running: root.opened && root.imagesLoaded && !root.layoutSettled && root.imageArray.length > 0
      onTriggered: root.settleReveal()
    }

    Item {
      id: card
      visible: root.opened && root.imagesLoaded && root.imageArray.length > 0
      opacity: root.layoutSettled ? 1 : 0
      width: Math.min(parent.width - 80, root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing) + 40)
      height: root.expandedHeight + Style.space(30) + root.bottomChromeHeight
      anchors.centerIn: parent

        MouseArea { anchors.fill: parent; enabled: root.layoutSettled; onClicked: {} }

        Item {
          id: carousel
          anchors.top: parent.top
          anchors.topMargin: Style.space(30)
          anchors.bottom: parent.bottom
          anchors.bottomMargin: root.bottomChromeHeight
          anchors.horizontalCenter: parent.horizontalCenter
          width: root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing)
          clip: false
          focus: true

          readonly property real itemStep: root.sliceWidth + root.sliceSpacing
          readonly property real previewX: (width - root.expandedWidth) / 2
          readonly property bool mirrored: LayoutMirroring.enabled

          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function(event) {
            if (root.deleteConfirmOpen) {
              if (deleteConfirm.handleKey(event)) event.accepted = true
              return
            }
            // Nothing is visible before the reveal: only let the user back
            // out, never filter into a dead end or apply an unseen pick.
            if (!root.layoutSettled) {
              if (event.key === Qt.Key_Escape) {
                root.cancel()
                event.accepted = true
              }
              return
            }
            if (event.key === Qt.Key_Escape) {
              if (root.filterText) {
                root.updateFilter("")
              } else {
                root.cancel()
              }
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              root.applySelected()
              event.accepted = true
            } else if (event.key === Qt.Key_Delete && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
              root.requestDeleteSelectedTheme()
              event.accepted = true
            } else if (root.x00Backgrounds && !root.filterable && event.key === Qt.Key_H && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
              // x00: H hearts the selected wallpaper, F switches Wallpapers/Favorites.
              root.toggleFav(root.currentPath())
              event.accepted = true
            } else if (root.x00Backgrounds && !root.filterable && event.key === Qt.Key_F && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
              root.setFavView(!root.favView)
              event.accepted = true
            } else if (root.x00Backgrounds && !root.filterable && event.key === Qt.Key_D && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
              // x00: D dislikes the selected wallpaper, T (or B) shows your tags.
              root.dislikeSelected()
              event.accepted = true
            } else if (root.x00Backgrounds && !root.filterable && (event.key === Qt.Key_B || event.key === Qt.Key_T) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
              root.setBlockedView(!root.blockedView)
              event.accepted = true
            } else if (root.filterable && Util.editsFilter(event, root.filterText)) {
              root.updateFilter(Util.editedFilter(event, root.filterText))
              event.accepted = true
            } else if (Util.readingKey(event) === Qt.Key_Left || (event.key === Qt.Key_Tab && event.modifiers & Qt.ShiftModifier) || event.key === Qt.Key_Backtab) {
              root.selectFromKeyboard(-1)
              event.accepted = true
            } else if (Util.readingKey(event) === Qt.Key_Right || event.key === Qt.Key_Tab) {
              root.selectFromKeyboard(1)
              event.accepted = true
            } else if (root.filterable && event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
              root.updateFilter(root.filterText + event.text)
              event.accepted = true
            }
          }

          Component.onCompleted: forceActiveFocus()

          Repeater {
            id: imageCards
            model: visibleImages
            onCountChanged: root.maybeReveal()

            delegate: Item {
              id: item
              required property int imageIndex
              required property int relativeIndex

              readonly property var imageData: root.imageArray[imageIndex]
              readonly property string filePath: imageData ? imageData.filePath : ""
              readonly property string fileName: imageData ? imageData.fileName : ""
              readonly property string thumbnailPath: imageData ? imageData.thumbnailPath : ""

              readonly property bool selected: imageIndex === root.selectedIndex
              readonly property bool previewReady: image.status === Image.Ready || image.status === Image.Error
              readonly property bool previewSettled: !thumbnailPath || previewReady
              onPreviewSettledChanged: if (previewSettled) root.maybeReveal()
              onSelectedChanged: if (selected && previewReady) root.neighborImagesEnabled = true

              readonly property real readingX: selected ? carousel.previewX : (relativeIndex < 0 ? carousel.previewX + relativeIndex * carousel.itemStep : carousel.previewX + root.expandedWidth + root.sliceSpacing + (relativeIndex - 1) * carousel.itemStep)
              // A mirrored (right-to-left) layout runs the carousel from the
              // right, so the next image sits where the reading continues.
              x: carousel.mirrored ? carousel.width - readingX - width : readingX
              width: selected ? root.expandedWidth : root.sliceWidth
              height: selected ? root.expandedHeight : root.sliceHeight
              y: selected ? 0 : (root.expandedHeight - root.sliceHeight) / 2
              z: selected ? 100 : 50 - Math.min(Math.abs(relativeIndex), 40)

              readonly property real skAbs: Math.abs(root.skewOffset)
              readonly property real topLeft: root.skewOffset >= 0 ? skAbs : 0
              readonly property real topRight: root.skewOffset >= 0 ? width : width - skAbs
              readonly property real bottomRight: root.skewOffset >= 0 ? width - skAbs : width
              readonly property real bottomLeft: root.skewOffset >= 0 ? 0 : skAbs

              Item {
                id: maskShape
                anchors.fill: parent
                visible: false
                layer.enabled: root.opened

                Shape {
                  anchors.fill: parent
                  antialiasing: true
                  preferredRendererType: Shape.CurveRenderer
                  ShapePath {
                    fillColor: "white"
                    strokeColor: "transparent"
                    startX: item.topLeft; startY: 0
                    PathLine { x: item.topRight; y: 0 }
                    PathLine { x: item.bottomRight; y: item.height }
                    PathLine { x: item.bottomLeft; y: item.height }
                    PathLine { x: item.topLeft; y: 0 }
                  }
                }
              }

              Item {
                anchors.fill: parent
                layer.enabled: maskShape.layer.enabled
                layer.smooth: true
                layer.effect: MultiEffect {
                  maskEnabled: true
                  maskSource: maskShape
                  maskThresholdMin: 0.3
                  maskSpreadAtMin: 0.3
                }

                Rectangle { anchors.fill: parent; color: root.dimColor }

                Image {
                  id: image
                  anchors.fill: parent
                  // Decode at the expanded card's physical size, off the GUI
                  // thread. Keep that size during navigation to avoid reloads.
                  // Departing cards release their images instead of retaining
                  // every preview visited in a large collection.
                  // Queue the selected preview first; neighbors must not delay
                  // the image the user opened the picker to see.
                  source: previewHold.held && (item.selected || root.neighborImagesEnabled) && item.thumbnailPath ? Util.fileUrl(item.thumbnailPath) : ""
                  sourceSize.width: Math.ceil(root.expandedWidth * Screen.devicePixelRatio)
                  sourceSize.height: Math.ceil(root.expandedHeight * Screen.devicePixelRatio)
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: false
                  smooth: true
                  opacity: status === Image.Ready ? 1 : 0
                  onStatusChanged: if (item.selected && (status === Image.Ready || status === Image.Error)) root.neighborImagesEnabled = true
                }

                Rectangle {
                  anchors.fill: parent
                  color: Util.alpha(root.dimColor, item.selected ? 0 : 0.42)
                }
              }

              Shape {
                anchors.fill: parent
                antialiasing: true
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                  fillColor: "transparent"
                  strokeColor: item.selected ? root.selectedBorder : root.unselectedBorder
                  strokeWidth: item.selected ? 3 : 1
                  startX: item.topLeft; startY: 0
                  PathLine { x: item.topRight; y: 0 }
                  PathLine { x: item.bottomRight; y: item.height }
                  PathLine { x: item.bottomLeft; y: item.height }
                  PathLine { x: item.topLeft; y: 0 }
                }
              }

              MouseArea {
                anchors.fill: parent
                enabled: root.layoutSettled
                cursorShape: Qt.PointingHandCursor
                onClicked: item.selected ? root.applySelected() : root.select(item.imageIndex)
              }

              // x00: heart. Always on the selected wallpaper (click to toggle);
              // on the side slices only when it's a favourite.
              Item {
                id: heart
                readonly property bool fav: root.isFav(item.filePath)
                readonly property bool hovered: heartHover.hovered
                visible: root.x00Backgrounds && (item.selected || fav)
                width: item.selected ? 40 : 24
                height: width
                x: item.selected ? item.topRight - width - 14 : (item.width - width) / 2
                y: item.selected ? 12 : item.height - height - 14
                z: 5

                // The scrub band above the carousel takes clicks once the
                // pointer moves; it asks this heart before applying.
                Component.onCompleted: if (item.selected) root.x00SelectedHeart = heart
                Component.onDestruction: if (root.x00SelectedHeart === heart) root.x00SelectedHeart = null
                Connections {
                  target: item
                  function onSelectedChanged() {
                    if (item.selected) root.x00SelectedHeart = heart
                    else if (root.x00SelectedHeart === heart) root.x00SelectedHeart = null
                  }
                }

                HoverHandler { id: heartHover; enabled: item.selected }

                Rectangle {
                  anchors.fill: parent
                  radius: width / 2
                  color: Util.alpha(root.dimColor, heart.hovered ? 0.78 : 0.55)
                }

                Shape {
                  width: 24
                  height: 24
                  anchors.centerIn: parent
                  scale: (heart.width * 0.58) / 24
                  antialiasing: true
                  preferredRendererType: Shape.CurveRenderer
                  ShapePath {
                    fillColor: heart.fav ? root.selectedBorder : "transparent"
                    strokeColor: heart.fav ? root.selectedBorder : root.foreground
                    strokeWidth: 2
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M12 20.5l-1.3-1.2C6 15 3 12.3 3 8.9 3 6.2 5.1 4 7.8 4c1.6 0 3.1.8 4.2 2 1.1-1.2 2.6-2 4.2-2C18.9 4 21 6.2 21 8.9c0 3.4-3 6.1-7.7 10.4L12 20.5z" }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  enabled: root.layoutSettled && item.selected
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.toggleFav(item.filePath)
                }
              }
            }
          }
        }

        // x00: Wallpapers | Favorites | Dislike | My tags, the hint line, and
        // the selected wallpaper's creator and tags (or your list, T).
        Column {
          visible: root.x00Backgrounds
          anchors.top: carousel.bottom
          anchors.topMargin: Style.space(18)
          anchors.horizontalCenter: carousel.horizontalCenter
          spacing: Style.space(8)

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(8)

            Repeater {
              model: [
                { key: "walls", icon: "\u{F02E9}", label: "Wallpapers" },
                { key: "favs", icon: "\u{F02D1}", label: "Favorites" },
                { key: "dislike", icon: "\u{F0512}", label: "Dislike" },
                { key: "mine", icon: "\u{F04CE}", label: "My tags" }
              ]
              delegate: Rectangle {
                id: pill
                required property var modelData
                readonly property string key: modelData.key
                readonly property bool active: key === "walls" ? !root.favView
                  : key === "favs" ? root.favView
                  : key === "dislike" ? !!root.dislikedPaths[root.currentPath()]
                  : root.blockedView
                readonly property color fill: key === "dislike" ? Commons.Color.urgent : root.selectedBorder
                width: pillRow.implicitWidth + Style.space(28)
                height: pillRow.implicitHeight + Style.space(12)
                radius: height / 2
                color: active ? fill : Util.alpha(root.dimColor, pillArea.containsMouse ? 0.85 : 0.6)
                border.width: active ? 0 : 1
                border.color: root.unselectedBorder

                Row {
                  id: pillRow
                  anchors.centerIn: parent
                  spacing: Style.space(7)
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: pill.key === "dislike" && pill.active ? "\u{F0511}" : pill.modelData.icon
                    color: pill.active ? root.dimColor : root.foreground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: pill.key === "dislike" && pill.active ? "Disliked"
                      : pill.key === "mine" && (root.blockedCount + root.likedCount) > 0
                        ? "My tags  " + root.blockedCount + " ⊘  " + root.likedCount + " ★"
                        : pill.modelData.label
                    color: pill.active ? root.dimColor : root.foreground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                    font.weight: Font.DemiBold
                  }
                }

                MouseArea {
                  id: pillArea
                  anchors.fill: parent
                  enabled: root.layoutSettled
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (pill.key === "walls") root.setFavView(false)
                    else if (pill.key === "favs") root.setFavView(true)
                    else if (pill.key === "dislike") root.dislikeSelected()
                    else root.setBlockedView(!root.blockedView)
                  }
                }
              }
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: root.favEmptyHint ? "No favourites yet: click the heart (or press H)"
              : (root.x00Hint !== "" ? root.x00Hint
              : "H heart     F favourites     D dislike     T my tags")
            color: root.foreground
            opacity: root.favEmptyHint || root.x00Hint !== "" ? 1 : 0.75
            style: Text.Outline
            styleColor: Util.alpha(root.dimColor, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }

          Item {
            id: tagArea
            width: Math.min(panel.width - Style.space(160), Style.space(1000))
            height: root.x00TagAreaHeight
            anchors.horizontalCenter: parent.horizontalCenter

            // Each chip: { kind: user|tag|word, id, name, state, word, label }
            readonly property var chips: {
              if (root.blockedView) return root.prefChips
              var out = []
              var info = root.tagInfo || {}
              if (info.uploader) out.push({ kind: "user", name: info.uploader.name, state: info.uploader.state || "", label: "\u{F0004} " + info.uploader.name })
              ;(info.tags || []).forEach(function(t) {
                out.push({ kind: "tag", id: t.id, name: t.name, state: t.state || "", word: t.word || "",
                           label: t.state === "word" ? t.name + "  (" + t.word + "*)" : t.name })
              })
              return out
            }

            Rectangle {
              anchors.fill: parent
              radius: Style.space(12)
              color: Util.alpha(root.dimColor, 0.55)
              border.width: 1
              border.color: Util.alpha(root.unselectedBorder, 0.6)
            }

            Text {
              id: tagLegend
              anchors.top: parent.top
              anchors.topMargin: Style.space(8)
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: root.blockedView
                ? "My tags: blocked (⊘, red) and favourites (★)  ·  click one to remove it"
                : "Click: block   ·   Right-click: favourite ★   ·   Shift+click: block the keyword (every tag with it)"
              color: root.foreground
              opacity: 0.85
              style: Text.Outline
              styleColor: Util.alpha(root.dimColor, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Text {
              anchors.centerIn: parent
              visible: tagArea.chips.length === 0
              textFormat: Text.PlainText
              text: root.blockedView ? "Nothing blocked or favourited yet"
                : (root.tagsLoading ? "Loading tags…"
                : (root.tagInfo.error ? "Tags need the internet"
                : (root.tagInfo.id ? "No tags on wallhaven for this one" : "Not from wallhaven: no tags")))
              color: root.foreground
              opacity: 0.6
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }

            Flickable {
              id: tagScroll
              anchors.top: tagLegend.bottom
              anchors.topMargin: Style.space(8)
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              anchors.bottomMargin: Style.space(10)
              contentWidth: width
              contentHeight: tagFlow.implicitHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              interactive: contentHeight > height

              WheelScroll { flickable: tagScroll }

              Flow {
                id: tagFlow
                width: tagScroll.width
                spacing: Style.space(6)

                Repeater {
                  model: tagArea.chips
                  delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property string st: modelData.state || ""
                    readonly property bool isUser: modelData.kind === "user"
                    width: chipText.implicitWidth + Style.space(20)
                    height: chipText.implicitHeight + Style.space(8)
                    radius: height / 2
                    color: st === "blocked" ? Util.alpha(Commons.Color.urgent, chipArea.containsMouse ? 0.55 : 0.4)
                      : st === "liked" ? Util.alpha(root.selectedBorder, chipArea.containsMouse ? 0.55 : 0.4)
                      : Util.alpha(root.dimColor, chipArea.containsMouse ? 0.95 : 0.75)
                    border.width: st === "word" || isUser ? 2 : 1
                    border.color: st === "blocked" || st === "word" ? Commons.Color.urgent
                      : st === "liked" ? root.selectedBorder : root.unselectedBorder

                    Text {
                      id: chipText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: (chip.st === "blocked" || chip.st === "word" ? "⊘ " : chip.st === "liked" ? "★ " : "") + chip.modelData.label
                      color: root.foreground
                      opacity: chip.st === "blocked" || chip.st === "word" ? 0.85 : 1
                      font.strikeout: chip.st === "blocked" || chip.st === "word"
                      font.family: Style.font.family
                      font.pixelSize: Style.font.bodySmall
                      font.weight: chip.isUser ? Font.DemiBold : Font.Normal
                    }

                    MouseArea {
                      id: chipArea
                      anchors.fill: parent
                      enabled: root.layoutSettled
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                      cursorShape: Qt.PointingHandCursor
                      onClicked: function(mouse) {
                        var m = chip.modelData
                        if (root.blockedView) root.prefClicked(m)
                        else if (chip.isUser) root.userClicked(m, mouse.button)
                        else root.tagClicked(m, mouse.button, mouse.modifiers)
                      }
                    }
                  }
                }
              }
            }
          }
        }

        Text {
          id: selectedLabel
          textFormat: Text.PlainText
          visible: root.showLabels
          anchors.top: carousel.bottom
          anchors.topMargin: Style.space(16)
          anchors.horizontalCenter: carousel.horizontalCenter
          width: root.expandedWidth
          text: root.currentLabel()
          color: root.foreground
          style: Text.Outline
          styleColor: Util.alpha(root.dimColor, 0.7)
          font.pixelSize: Style.font.display
          font.weight: Font.DemiBold
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          visible: root.filterable && root.filterText
          anchors.top: selectedLabel.bottom
          anchors.topMargin: Style.space(8)
          anchors.horizontalCenter: carousel.horizontalCenter
          width: root.expandedWidth
          text: root.filterText
          color: root.foreground
          opacity: 0.85
          style: Text.Outline
          styleColor: Util.alpha(root.dimColor, 0.7)
          font.pixelSize: Style.font.title
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
        }
    }

    Item {
      id: scrubBand
      anchors.left: parent.left
      anchors.right: parent.right
      y: card.y + carousel.y
      height: carousel.height

      MouseArea {
        anchors.fill: parent
        enabled: root.scrubAnchor !== null
        cursorShape: Qt.PointingHandCursor
        // x00: a click on the selected card's heart toggles it, not applies.
        onClicked: function(mouse) {
          if (root.x00OverHeart(Qt.point(mouse.x, mouse.y))) root.toggleFav(root.currentPath())
          else root.applySelected()
        }
      }

      HoverHandler {
        enabled: root.opened && root.layoutSettled && !root.deleteConfirmOpen && root.imageArray.length > 0
        onPointChanged: if (hovered) root.handlePointerMove(point.position)
        onHoveredChanged: if (!hovered) root.scrubAnchor = null
      }
    }

    // Unlike the picker itself, the confirmation keeps the faded backdrop:
    // a destructive choice should take over the screen.
    ConfirmDialog {
      id: deleteConfirm
      anchors.fill: parent
      opened: root.deleteConfirmOpen
      z: 10
      message: Commons.I18n.t("imagePicker.deleteTheme").arg(root.pendingDeleteTheme ? root.labelForPath(root.pendingDeleteTheme) : "")
      confirmText: Commons.I18n.t("common.delete")
      background: root.dimColor
      foreground: root.foreground
      onCanceled: root.cancelDeleteTheme()
      onConfirmed: root.confirmDeleteTheme()
    }
  }
}
