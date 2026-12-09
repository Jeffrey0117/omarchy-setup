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
        title: TitlesModel.clean(title),
        busy: TitlesModel.isBusy(title),
        focused: !!toplevel.activated,
        x: place.x, y: place.y, width: place.width, height: place.height
      }
    }
    return found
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
    root.syncAddresses()
    Hyprland.refreshToplevels()
  }

  ShellIpc {
    target: "window-titles"
    function toggle(): string { root.titlesShown = !root.titlesShown; return root.titlesShown ? "shown" : "hidden" }
    function show(): string { root.titlesShown = true; return "shown" }
    function hide(): string { root.titlesShown = false; return "hidden" }
    function refresh(): string { Hyprland.refreshToplevels(); return "ok" }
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
