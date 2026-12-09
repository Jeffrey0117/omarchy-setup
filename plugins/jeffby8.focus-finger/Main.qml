import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons

// A pointing hand on the window that has the keyboard, since a border alone
// is easy to miss among several terminals that look the same.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Look, read live from ~/.config/omarchy/focus-finger.json.
  property var settings: ({})
  function number(key, fallback, low, high) {
    var v = root.settings ? root.settings[key] : undefined
    return typeof v === "number" && isFinite(v) ? Math.max(low, Math.min(high, v)) : fallback
  }
  readonly property int size: Style.space(number("size", 44, 12, 200))
  readonly property real overhang: number("overhang", 0.35, 0, 1)
  readonly property string glyph: root.settings && typeof root.settings.glyph === "string" && root.settings.glyph !== ""
    ? root.settings.glyph.slice(0, 8) : "\u{1F447}"
  // Which edge of the window the hand sits on: top, bottom, left or right.
  readonly property string edge: {
    var e = root.settings ? String(root.settings.edge || "") : ""
    return ["top", "bottom", "left", "right"].indexOf(e) >= 0 ? e : "top"
  }
  readonly property bool onlyWhenSeveral: !(root.settings && root.settings.onlyWhenSeveral === false)

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/focus-finger.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        if (parsed && typeof parsed === "object") root.settings = parsed
      } catch (e) {}
    }
  }

  // The focused window, when it is on a workspace some monitor shows.
  readonly property var target: {
    var shown = {}
    var monitors = Hyprland.monitors.values
    for (var m = 0; m < monitors.length; m++) {
      if (monitors[m].activeWorkspace) shown[monitors[m].activeWorkspace.id] = true
    }
    var toplevels = Hyprland.toplevels.values
    var found = null
    var beside = 0
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      if (!toplevel.workspace || !shown[toplevel.workspace.id]) continue
      var ipc = toplevel.lastIpcObject
      if (!ipc || !ipc.at || !ipc.size || !(ipc.at.length >= 2) || !(ipc.size.length >= 2)) continue
      if (!toplevel.activated) continue
      found = {
        address: String(toplevel.address || ""),
        workspace: toplevel.workspace.id,
        x: Number(ipc.at[0]), y: Number(ipc.at[1]), width: Number(ipc.size[0]), height: Number(ipc.size[1])
      }
    }
    if (!found || !(found.width > 0 && found.height > 0)) return null
    for (var j = 0; j < toplevels.length; j++) {
      if (toplevels[j].workspace && toplevels[j].workspace.id === found.workspace) beside++
    }
    found.several = beside > 1
    return found
  }

  // Where a window lies is only learned by asking, so ask when the focus or
  // the layout may have changed, and again once it has settled.
  readonly property var placeEvents: ["activewindowv2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode", "workspacev2", "focusedmonv2", "fullscreen", "activespecialv2", "configreloaded"]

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

  Component.onCompleted: Hyprland.refreshToplevels()

  PanelWindow {
    id: hand

    readonly property var info: root.target
    // The screen the window's middle is on.
    readonly property var home: {
      if (!info) return null
      var centerX = info.x + info.width / 2
      var centerY = info.y + info.height / 2
      var screens = Quickshell.screens
      for (var i = 0; i < screens.length; i++) {
        var candidate = screens[i]
        if (centerX >= candidate.x && centerX < candidate.x + candidate.width
            && centerY >= candidate.y && centerY < candidate.y + candidate.height) return candidate
      }
      return null
    }

    readonly property int box: Math.round(root.size * 1.25)
    readonly property int out: Math.round(box * root.overhang)
    // Middle of the chosen edge, hanging part of the way off the window.
    readonly property int wantLeft: !info ? 0
      : root.edge === "left" ? info.x - out
      : root.edge === "right" ? info.x + info.width - box + out
      : info.x + Math.round((info.width - box) / 2)
    readonly property int wantTop: !info ? 0
      : root.edge === "top" ? info.y - out
      : root.edge === "bottom" ? info.y + info.height - box + out
      : info.y + Math.round((info.height - box) / 2)
    readonly property int handLeft: !home ? 0 : Math.max(home.x, Math.min(home.x + home.width - box, wantLeft))
    readonly property int handTop: !home ? 0 : Math.max(home.y, Math.min(home.y + home.height - box, wantTop))

    screen: home
    visible: !!info && !!home && (info.several || !root.onlyWhenSeveral)
    color: "transparent"
    implicitWidth: box
    implicitHeight: box
    anchors { left: true; top: true }
    margins { left: hand.handLeft - (home ? home.x : 0); top: hand.handTop - (home ? home.y : 0) }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "focus-finger"
    mask: Region {}

    Text {
      id: glyph
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.glyph
      font.pixelSize: root.size
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter

      // Arrive with a small fade so the eye catches where the focus went.
      property string shownOn: hand.info ? hand.info.address : ""
      onShownOnChanged: arrive.restart()
      SequentialAnimation {
        id: arrive
        PropertyAction { target: glyph; property: "opacity"; value: 0 }
        PropertyAction { target: glyph; property: "scale"; value: 0.95 }
        ParallelAnimation {
          NumberAnimation { target: glyph; property: "opacity"; to: 1; duration: Style.duration(180); easing.type: Easing.OutCubic }
          NumberAnimation { target: glyph; property: "scale"; to: 1; duration: Style.duration(180); easing.type: Easing.OutCubic }
        }
      }
    }
  }
}
