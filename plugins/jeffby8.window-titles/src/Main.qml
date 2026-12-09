import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import "TitlesModel.js" as TitlesModel

// A label on the top edge of every window on show, with the window's title.
// Hyprland draws no title bars and the terminal has no tabs, so a window is
// otherwise told from its neighbours only by what is in it.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Turned off and on with `omarchy-shell window-titles toggle`.
  property bool titlesShown: true

  // Every window on a workspace some monitor shows, by address.
  readonly property var windows: {
    var shownWorkspaces = {}
    var monitors = Hyprland.monitors.values
    for (var m = 0; m < monitors.length; m++) {
      if (monitors[m].activeWorkspace) shownWorkspaces[monitors[m].activeWorkspace.id] = true
    }
    var found = {}
    // Each workspace's windows, to number them as they lie: left to right,
    // then top to bottom. One scrolled off the screen still counts.
    var rows = {}
    var floats = {}
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      var ipc = toplevel.lastIpcObject
      if (!toplevel.workspace || !shownWorkspaces[toplevel.workspace.id]) continue
      // Hyprland's lists arrive as Qt lists, which Array.isArray does not know.
      if (!ipc || !ipc.at || !ipc.size || !(ipc.at.length >= 2) || !(ipc.size.length >= 2)) continue
      var address = String(toplevel.address || "")
      var title = String(toplevel.title || "")
      var place = { x: Number(ipc.at[0]), y: Number(ipc.at[1]), width: Number(ipc.size[0]), height: Number(ipc.size[1]) }
      if (!address || !(place.width > 0 && place.height > 0)) continue
      found[address] = {
        title: root.names[address] || TitlesModel.clean(title),
        busy: TitlesModel.isBusy(title),
        focused: !!toplevel.activated,
        hue: root.hueOf(root.slots[address]),
        index: 1,
        total: 1,
        done: !!root.finished[address],
        floating: !!ipc.floating,
        pinned: TitlesModel.hasTag(ipc.tags, "pinned-left"),
        covered: false,
        x: place.x, y: place.y, width: place.width, height: place.height
      }
      // A floating window lies over the tiled ones rather than among them: it
      // is not numbered with them, and what it hides has no label.
      var workspace = toplevel.workspace.id
      if (found[address].floating) {
        if (!floats[workspace]) floats[workspace] = []
        floats[workspace].push(address)
        found[address].total = 0
        continue
      }
      if (!rows[workspace]) rows[workspace] = []
      rows[workspace].push(address)
    }
    for (var id in rows) {
      var row = rows[id]
      row.sort(function(left, right) {
        var a = found[left], b = found[right]
        if (a.x !== b.x) return a.x - b.x
        if (a.y !== b.y) return a.y - b.y
        return left < right ? -1 : 1
      })
      var over = floats[id] || []
      for (var n = 0; n < row.length; n++) {
        var tile = found[row[n]]
        tile.index = n + 1
        tile.total = row.length
        var centerX = tile.x + tile.width / 2
        var centerY = tile.y + tile.height / 2
        for (var f = 0; f < over.length; f++) {
          var top = found[over[f]]
          var under = centerX >= top.x && centerX <= top.x + top.width && centerY >= top.y && centerY <= top.y + top.height
          // Scrolled off past a window pinned to the left edge: its label
          // would be drawn at that edge, on the pinned window's own.
          var behind = centerX < top.x && top.x < 40
          if (under || behind) tile.covered = true
        }
      }
    }
    return found
  }

  // Each window keeps a colour of its own for as long as it lives: the slot
  // it was given when first seen, the lowest one free, so the few windows
  // open at once are as far apart in colour as can be.
  property var slots: ({})

  // Slots step round the colour wheel by the golden angle, which keeps any
  // run of them well apart.
  function hueOf(slot) {
    return slot === undefined ? 0.55 : ((slot * 137.508 + 200) % 360) / 360
  }

  function syncSlots() {
    var toplevels = Hyprland.toplevels.values
    var next = {}
    var taken = {}
    var changed = false
    for (var i = 0; i < toplevels.length; i++) {
      var address = String(toplevels[i].address || "")
      if (address && root.slots[address] !== undefined) {
        next[address] = root.slots[address]
        taken[next[address]] = true
      }
    }
    for (var j = 0; j < toplevels.length; j++) {
      var fresh = String(toplevels[j].address || "")
      if (!fresh || next[fresh] !== undefined) continue
      var slot = 0
      while (taken[slot]) slot++
      next[fresh] = slot
      taken[slot] = true
      changed = true
    }
    if (changed || Object.keys(next).length !== Object.keys(root.slots).length) root.slots = next
    root.paintBorders()
  }

  // The focused window's border takes the window's own colour, so the glow
  // round the window in use matches the label under it. Each window is told
  // once; Hyprland keeps the colour for as long as the window lives.
  property var painted: ({})
  function borderHex(slot) {
    var tint = Qt.hsla(root.hueOf(slot), 0.7, 0.66, 1)
    function pair(part) {
      var text = Math.round(Math.max(0, Math.min(1, part)) * 255).toString(16)
      return text.length < 2 ? "0" + text : text
    }
    return pair(tint.r) + pair(tint.g) + pair(tint.b)
  }
  function paintBorders() {
    var next = {}
    for (var address in root.slots) {
      var hex = root.borderHex(root.slots[address])
      next[address] = hex
      if (root.painted[address] === hex) continue
      if (!/^(0x)?[0-9a-fA-F]+$/.test(address)) continue
      var target = address.indexOf("0x") === 0 ? address : "0x" + address
      Quickshell.execDetached(["hyprctl", "dispatch",
        "hl.dsp.window.set_prop({window='address:" + target + "', prop='active_border_color', value='rgb(" + hex + ")'})"])
    }
    root.painted = next
  }

  Connections {
    target: Hyprland.toplevels
    function onValuesChanged() { root.syncSlots() }
  }

  // A Claude Code session that has finished its turn while nobody was looking:
  // a notification says which, and takes you there when acted on, and its
  // label carries a tick until the window is next focused. Watched on every
  // workspace, by the mark the session puts in its window's title.
  property var finished: ({})
  // Address to when the session there was first seen at work.
  property var working: ({})
  // A turn shorter than this is not worth a notification.
  readonly property int worthTelling: 8000

  function watchSessions() {
    var toplevels = Hyprland.toplevels.values
    var now = Date.now()
    var stillWorking = {}
    var nextFinished = {}
    var changed = false
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      var address = String(toplevel.address || "")
      if (!address) continue
      var title = String(toplevel.title || "")
      var focused = !!toplevel.activated
      if (TitlesModel.isBusy(title)) {
        stillWorking[address] = root.working[address] || now
        if (root.finished[address]) changed = true
        continue
      }
      var since = root.working[address]
      if (since && TitlesModel.isIdle(title) && !focused && now - since >= root.worthTelling) {
        nextFinished[address] = true
        changed = true
        root.tell(address, root.names[address] || TitlesModel.clean(title), toplevel.workspace ? toplevel.workspace.id : 0)
      } else if (root.finished[address] && !focused) {
        nextFinished[address] = true
      } else if (root.finished[address]) {
        changed = true
      }
    }
    root.working = stillWorking
    if (changed) root.finished = nextFinished
  }

  function tell(address, title, workspace) {
    if (!/^(0x)?[0-9a-fA-F]+$/.test(address)) return
    var target = address.indexOf("0x") === 0 ? address : "0x" + address
    Quickshell.execDetached(["omarchy-notification-send", "-g", "\u2713",
      "Claude \u505a\u5b8c\u4e86", title + (workspace > 0 ? "  \u00b7  \u5de5\u4f5c\u5340 " + workspace : ""),
      "--exec", "hyprctl", "dispatch", "hl.dsp.focus({ window = 'address:" + target + "' })"])
  }

  Timer { interval: 1000; running: true; repeat: true; onTriggered: root.watchSessions() }

  // The list of every session, opened with `omarchy-shell window-titles
  // sessions`. Read afresh each time it opens.
  // Names given by hand in the sessions list, by window address: shown in
  // place of the title Claude gives the session, for as long as the window
  // and the shell both live.
  property var names: ({})

  function rename(address, name) {
    var next = {}
    for (var key in root.names) next[key] = root.names[key]
    if (name) next[address] = name
    else delete next[address]
    root.names = next
    root.sessionList = root.readSessions()
  }

  property bool sessionsShown: false
  property var sessionList: []

  function readSessions() {
    var toplevels = Hyprland.toplevels.values
    var found = []
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      var address = String(toplevel.address || "")
      var title = String(toplevel.title || "")
      var busy = TitlesModel.isBusy(title)
      if (!address || !(busy || TitlesModel.isIdle(title))) continue
      var workspace = toplevel.workspace ? toplevel.workspace.id : 0
      if (!(workspace > 0)) continue
      found.push({
        address: address,
        title: root.names[address] || TitlesModel.clean(title),
        named: !!root.names[address],
        workspace: workspace,
        busy: busy,
        done: !!root.finished[address],
        hue: root.hueOf(root.slots[address]),
        focused: !!toplevel.activated
      })
    }
    found.sort(function(a, b) { return a.workspace - b.workspace || (a.address < b.address ? -1 : 1) })
    return found
  }

  function goTo(address) {
    root.sessionsShown = false
    if (!/^(0x)?[0-9a-fA-F]+$/.test(address)) return
    var target = address.indexOf("0x") === 0 ? address : "0x" + address
    Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ window = 'address:" + target + "' })"])
  }

  LazyLoader {
    active: root.sessionsShown

    SessionsPanel {
      service: root
      sessions: root.sessionList
      // Starts on the session after the one in use: Enter alone goes on to
      // the next.
      chosen: {
        for (var i = 0; i < root.sessionList.length; i++) {
          if (root.sessionList[i].focused) return (i + 1) % root.sessionList.length
        }
        return 0
      }
      onPicked: function(address) { root.goTo(address) }
      onRenamed: function(address, name) { root.rename(address, name) }
      onDismissed: root.sessionsShown = false
    }
  }

  // Kept the same list while the same windows are on show, so a title or a
  // focus change redraws a label rather than making it anew.
  property var addresses: []
  function syncAddresses() {
    var next = Object.keys(root.windows).sort()
    if (next.join(" ") !== root.addresses.join(" ")) root.addresses = next
  }
  onWindowsChanged: root.syncAddresses()

  // Where a window lies is only learned by asking, so ask when one may have
  // come, gone, or moved, and again once the layout has settled.
  readonly property var placeEvents: ["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "workspacev2", "focusedmonv2", "fullscreen", "activespecialv2", "configreloaded"]

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (root.placeEvents.indexOf(name) < 0) return
      askSoon.restart()
      askSettled.restart()
    }
  }

  Timer { id: askSoon; interval: 60; onTriggered: Hyprland.refreshToplevels() }
  Timer { id: askSettled; interval: 450; onTriggered: Hyprland.refreshToplevels() }

  Component.onCompleted: {
    root.syncSlots()
    root.syncAddresses()
    Hyprland.refreshToplevels()
  }

  ShellIpc {
    target: "window-titles"
    function toggle(): string { root.titlesShown = !root.titlesShown; return root.titlesShown ? "shown" : "hidden" }
    function show(): string { root.titlesShown = true; return "shown" }
    function hide(): string { root.titlesShown = false; return "hidden" }
    function refresh(): string { Hyprland.refreshToplevels(); return "ok" }
    function sessions(): string {
      if (!root.sessionsShown) root.sessionList = root.readSessions()
      root.sessionsShown = !root.sessionsShown
      return root.sessionsShown ? "shown" : "hidden"
    }
    // For trying a name without the keyboard: address, then the name.
    function rename(address: string, name: string): string { root.rename(address, name); return "ok" }
    function sessionsState(): string { return JSON.stringify(root.readSessions()) }
    // For looking into a label that is missing or misplaced.
    function state(): string { return JSON.stringify({ addresses: root.addresses, windows: root.windows, toplevels: Hyprland.toplevels.values.length }) }
  }

  Variants {
    model: root.addresses

    delegate: Component {
      TitleLabel {
        required property var modelData

        service: root
        address: modelData
      }
    }
  }
}
