import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons

// Two arrows halfway down the right edge of the focused window. Resting the
// pointer on one scrolls that window, for a touchpad that scrolls badly. They
// sit in the window rather than at an edge of the screen so that reaching
// them never carries the pointer, and the focus with it, into another window.
// The scrolling itself is done by scroll-helper, a virtual pointer.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Turned off and on with `omarchy-shell scroll-arrows toggle`.
  property bool arrowsShown: true
  property real sentSpeed: 0
  // The focused window's place on the desktop, or null with none focused or
  // one fullscreen.
  property var target: null
  // The focused window's own colour: the one the window-titles plugin gave
  // its border, read back from Hyprland. The theme's accent until it is known.
  property string targetAddress: ""
  // Somewhere else to stand, asked for by another plugin with a thing of its
  // own to scroll that is no window (the sessions list): a place on the
  // desktop and a colour. While set, it is used in place of the focused
  // window's.
  property var aimed: null
  property color aimedTint: Color.accent
  property color tint: Color.accent

  // Hyprland events after which the focused window may be another one, or
  // the same one somewhere else.
  readonly property var movingEvents: ["activewindowv2", "openwindow", "closewindow", "movewindowv2", "workspacev2", "focusedmonv2", "fullscreen", "changefloatingmode", "activespecialv2", "configreloaded"]

  // In wheel notches per second.
  function scrollAt(notchesPerSecond) {
    var speed = Math.round(notchesPerSecond * 10) / 10
    if (speed === root.sentSpeed) return
    if (!helper.running) {
      if (speed === 0) { root.sentSpeed = 0; return }
      helper.running = true
    }
    root.sentSpeed = speed
    helper.write(speed + "\n")
  }

  function readTarget(json) {
    var found = null
    try {
      var info = JSON.parse(json)
      var usable = info && Array.isArray(info.at) && Array.isArray(info.size) && !(info.fullscreen >= 2)
      if (usable) found = { x: Number(info.at[0]), y: Number(info.at[1]), width: Number(info.size[0]), height: Number(info.size[1]) }
      if (found && !(isFinite(found.x) && isFinite(found.y) && found.width > 0 && found.height > 0)) found = null
    } catch (error) {
      found = null
    }
    var old = root.target
    var same = (!old && !found) || (old && found && old.x === found.x && old.y === found.y && old.width === found.width && old.height === found.height)
    if (!same) root.target = found

    var address = ""
    try { address = String(JSON.parse(json).address || "") } catch (error) { address = "" }
    root.targetAddress = /^0x[0-9a-fA-F]+$/.test(address) ? address : ""
    if (!root.targetAddress) root.tint = Color.accent
    else if (!borderColor.running) borderColor.running = true
  }

  // Hyprland answers with the colour as "aarrggbb" and an angle.
  function readTint(text) {
    var found = /^\s*[0-9a-fA-F]{2}([0-9a-fA-F]{6})\b/.exec(String(text || ""))
    root.tint = found ? "#" + found[1] : Color.accent
  }

  function refresh() {
    if (!activeWindow.running) activeWindow.running = true
    else refreshSoon.restart()
  }

  Component.onCompleted: root.refresh()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (root.movingEvents.indexOf(name) < 0) return
      refreshSoon.restart()
      // Again once the windows have settled where the layout sends them.
      refreshSettled.restart()
    }
  }

  Timer { id: refreshSoon; interval: 40; onTriggered: root.refresh() }
  Timer { id: refreshSettled; interval: 450; onTriggered: root.refresh() }

  Process {
    id: activeWindow
    command: ["hyprctl", "-j", "activewindow"]
    stdout: StdioCollector { onStreamFinished: root.readTarget(text) }
  }

  Process {
    id: borderColor
    command: ["hyprctl", "getprop", "address:" + root.targetAddress, "active_border_color"]
    stdout: StdioCollector { onStreamFinished: root.readTint(text) }
  }

  Process {
    id: helper
    command: [Qt.resolvedUrl("../scroll-helper").toString().replace("file://", "")]
    stdinEnabled: true
    running: true
    onExited: root.sentSpeed = 0
  }

  ShellIpc {
    target: "scroll-arrows"
    function toggle(): string { root.arrowsShown = !root.arrowsShown; return root.arrowsShown ? "shown" : "hidden" }
    function show(): string { root.arrowsShown = true; return "shown" }
    function hide(): string { root.arrowsShown = false; return "hidden" }
    function refresh(): string { root.refresh(); return "ok" }
    function aim(x: int, y: int, width: int, height: int, tint: string): string {
      if (!(width > 0 && height > 0)) return "no"
      root.aimedTint = /^#[0-9a-fA-F]{6}$/.test(tint) ? tint : Color.accent
      root.aimed = { x: x, y: y, width: width, height: height }
      return "aimed"
    }
    function release(): string { root.aimed = null; return "released" }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      Arrows {
        required property var modelData

        screen: modelData
        home: modelData
        service: root
      }
    }
  }
}
