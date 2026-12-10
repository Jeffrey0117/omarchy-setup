import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// One screen's pair of arrows, shown while the focused window is on it. A
// scroll event goes to whatever is under the pointer, which would be these
// arrows, so once the pointer has rested on one the window gives up its input
// region and lets the pointer fall through to the app below. From then on it
// follows the pointer by asking Hyprland where it is, only while scrolling,
// and takes its input region back when the pointer has left.
PanelWindow {
  id: window

  property var service: null
  // The screen these arrows are for. Read in place of `screen`, which the
  // window itself changes as it is shown and hidden.
  property var home: null

  readonly property int arrowsWidth: buttonSize
  readonly property int arrowsHeight: buttonSize * 2 + gap

  readonly property int buttonSize: Style.space(44)
  readonly property int gap: Style.space(4)
  // In from the window's right edge far enough to clear a scrollbar.
  readonly property int insetRight: Style.space(22)
    // How far outside the arrows the pointer may stray before scrolling stops.
  readonly property int slack: Style.space(6)
  // Wheel notches per second: slowest where the two arrows meet, fastest at
  // the far end of each.
  readonly property real slowSpeed: 3
  readonly property real fastSpeed: 12
  readonly property int dwellTime: 80

  readonly property bool aimed: !!service && !!service.aimed
  readonly property var target: service ? (service.aimed || service.target) : null
  // The focused window's colour, so the arrows read as part of that window.
  readonly property color tint: !service ? Commons.Color.accent : aimed ? service.aimedTint : service.tint
  // Whether the focused window is on this screen and has room for the arrows.
  readonly property bool onThisScreen: {
    if (!target || !home) return false
    var centerX = target.x + target.width / 2
    var centerY = target.y + target.height / 2
    if (centerX < home.x || centerX >= home.x + home.width) return false
    if (centerY < home.y || centerY >= home.y + home.height) return false
    return target.width >= arrowsWidth + insetRight * 2 && target.height >= arrowsHeight * 2
  }
  // Where the arrows' top-left corner is on the desktop, kept on the screen.
  readonly property int arrowsLeft: !onThisScreen ? 0
    : Math.max(home.x, Math.min(home.x + home.width - arrowsWidth, target.x + target.width - insetRight - arrowsWidth))
  readonly property int arrowsTop: !onThisScreen ? 0
    : Math.max(home.y, Math.min(home.y + home.height - arrowsHeight, target.y + Math.round((target.height - arrowsHeight) / 2)))

  // -1 up, 1 down, 0 neither.
  property int hoverDirection: 0
  property int direction: 0
  property bool passthrough: false

  visible: !!service && service.arrowsShown && onThisScreen
  color: "transparent"
  implicitWidth: arrowsWidth
  implicitHeight: arrowsHeight
  anchors { left: true; top: true }
  margins { left: window.arrowsLeft - (home ? home.x : 0); top: window.arrowsTop - (home ? home.y : 0) }
  exclusionMode: ExclusionMode.Ignore
  // What it is aimed at is itself above the windows.
  WlrLayershell.layer: window.aimed ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "scroll-arrows"
  mask: window.passthrough ? emptyRegion : fullRegion

  Region { id: emptyRegion }
  Region { id: fullRegion; item: arrows }

  onVisibleChanged: if (!visible) window.stop()
  Component.onDestruction: if (window.passthrough && service) service.scrollAt(0)

  function start(towards) {
    window.direction = towards
    window.passthrough = true
    if (service) service.scrollAt(towards * window.slowSpeed)
  }

  function stop() {
    if (window.passthrough && service) service.scrollAt(0)
    window.passthrough = false
    window.direction = 0
  }

  // The scroll speed for a pointer at these desktop coordinates: signed by
  // the arrow it is on, 0 off both.
  function speedAt(globalX, globalY) {
    var x = globalX - window.arrowsLeft
    var y = globalY - window.arrowsTop
    if (x < -window.slack || x > window.arrowsWidth + window.slack) return 0
    if (y < -window.slack || y > window.arrowsHeight + window.slack) return 0
    var half = window.arrowsHeight / 2
    var reach = Math.max(0, Math.min(1, Math.abs(y - half) / half))
    // Squared, so most of each arrow is the slow end.
    var speed = window.slowSpeed + (window.fastSpeed - window.slowSpeed) * reach * reach
    return y < half ? -speed : speed
  }

  function follow(output) {
    var match = /^\s*(-?\d+),\s*(-?\d+)/.exec(output)
    var speed = match ? window.speedAt(parseInt(match[1]), parseInt(match[2])) : 0
    if (speed === 0) { window.stop(); return }
    window.direction = speed < 0 ? -1 : 1
    if (service) service.scrollAt(speed)
  }

  // A pointer only passing over the arrows scrolls nothing.
  Timer {
    interval: window.dwellTime
    running: window.hoverDirection !== 0 && !window.passthrough
    onTriggered: window.start(window.hoverDirection)
  }

  Timer {
    interval: 50
    repeat: true
    running: window.passthrough
    onTriggered: if (!cursor.running) cursor.running = true
  }

  Process {
    id: cursor
    command: ["hyprctl", "cursorpos"]
    stdout: StdioCollector { onStreamFinished: if (window.passthrough) window.follow(text) }
    onExited: function(exitCode) { if (exitCode !== 0) window.stop() }
  }

  Column {
    id: arrows
    anchors.fill: parent
    spacing: window.gap

    Repeater {
      model: [{ towards: -1, glyph: "\u{F0143}" }, { towards: 1, glyph: "\u{F0140}" }]

      delegate: Rectangle {
        id: arrow

        required property var modelData
        readonly property bool hovered: hover.hovered && !window.passthrough
        readonly property bool scrolling: window.direction === modelData.towards

        width: window.buttonSize
        height: window.buttonSize
        radius: Style.cornerRadius
        color: scrolling ? window.tint : Commons.Color.popups.background
        border.width: Math.max(1, Style.space(2))
        border.color: window.tint
        opacity: scrolling ? 0.95 : hovered ? 0.85 : 0.4

        Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: arrow.modelData.glyph
          color: arrow.scrolling ? Commons.Color.background : window.tint
          font.family: Style.font.family
          font.pixelSize: Style.font.display
        }

        HoverHandler {
          id: hover
          onHoveredChanged: {
            if (hovered) window.hoverDirection = arrow.modelData.towards
            else if (window.hoverDirection === arrow.modelData.towards) window.hoverDirection = 0
          }
        }
      }
    }
  }
}
