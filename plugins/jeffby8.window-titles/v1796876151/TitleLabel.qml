import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// One window's label: a pill sitting on the middle of the window's bottom
// edge, half over the gap below. Only to be looked at: it takes no clicks, so
// nothing under it is out of reach.
PanelWindow {
  id: window

  property var service: null
  property string address: ""

  readonly property var info: service && service.windows[address] ? service.windows[address] : null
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

  readonly property bool focused: !!info && info.focused
  // Which of the workspace's windows this is, and of how many, ahead of the
  // title: "2/3". Left out of a window that is alone. A window pinned to the
  // left has a pin there instead: Super + Left and Right pass it by.
  readonly property string caption: !info ? "" : (info.done ? "\u2713 " : "") + (info.pinned ? "\ud83d\udccc " : info.total > 1 ? info.index + "/" + info.total + "  " : "") + info.title
  // Outside the pill, a dot for each window before this one to its left and
  // for each after to its right: what Super + Left and Right lead to.
  readonly property int most: 6
  readonly property int before: info && info.total > 1 ? Math.min(most, info.index - 1) : 0
  readonly property int after: info && info.total > 1 ? Math.min(most, info.total - info.index) : 0
  readonly property int stepSize: Style.space(10)
  readonly property int stepGap: Style.space(7)
  function roomFor(count) { return count ? count * (stepSize + stepGap) + Style.space(2) : 0 }
  readonly property int leftRoom: roomFor(before)
  readonly property int rightRoom: roomFor(after)
  // The window's own colour: the pill is filled with it while the window has
  // the focus, and outlined and lettered in it otherwise.
  readonly property color tint: Qt.hsla(info ? info.hue : 0.55, 0.7, 0.66, 1)

  readonly property int padX: Style.space(8)
  readonly property int pillHeight: Style.font.bodySmall + Style.space(8)
  // Kept clear at each end of the window's edge, and how much of the pill
  // hangs below the window's bottom.
  readonly property int insetRight: Style.space(14)
  readonly property int lift: Math.round(pillHeight / 2)
  readonly property int maxWidth: info ? Math.max(Style.space(60), Math.min(Style.space(340), info.width - insetRight * 2)) : Style.space(60)
  readonly property int dotRoom: info && info.busy ? dot.width + Style.space(5) : 0
  readonly property int pillWidth: Math.min(maxWidth, Math.ceil(metrics.advanceWidth) + dotRoom + padX * 2)

  readonly property int pillLeft: !info || !home ? 0
    : Math.max(home.x, Math.min(home.x + home.width - pillWidth, info.x + Math.round((info.width - pillWidth) / 2)))
  readonly property int pillTop: !info || !home ? 0
    : Math.max(home.y, Math.min(home.y + home.height - pillHeight, info.y + info.height - pillHeight + lift))

  screen: home
  visible: !!service && service.titlesShown && !!info && !!home && info.title !== "" && !info.covered
  color: "transparent"
  implicitWidth: leftRoom + pillWidth + rightRoom
  implicitHeight: pillHeight
  anchors { left: true; top: true }
  margins { left: Math.max(0, window.pillLeft - window.leftRoom - (home ? home.x : 0)); top: window.pillTop - (home ? home.y : 0) }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "window-titles"
  mask: Region {}

  TextMetrics {
    id: metrics
    font: label.font
    text: window.caption
  }

  component Steps: Row {
    property int count: 0

    spacing: window.stepGap
    anchors.verticalCenter: pill.verticalCenter

    Repeater {
      model: parent.count

      delegate: Rectangle {
        width: window.stepSize
        height: width
        radius: width / 2
        color: window.tint
        border.width: 1
        border.color: Util.alpha(Commons.Color.background, 0.9)
      }
    }
  }

  Steps {
    count: window.before
    anchors.right: pill.left
    anchors.rightMargin: window.stepGap
  }

  Steps {
    count: window.after
    anchors.left: pill.right
    anchors.leftMargin: window.stepGap
  }

  Rectangle {
    id: pill
    x: window.leftRoom
    width: window.pillWidth
    height: parent.height
    radius: height / 2
    color: window.focused ? window.tint : Util.alpha(Commons.Color.background, 0.92)
    border.width: Math.max(1, Style.space(1))
    border.color: window.tint

    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    // A Claude Code session at work.
    Rectangle {
      id: dot
      visible: !!window.info && window.info.busy
      width: Style.space(6)
      height: width
      radius: width / 2
      anchors.left: parent.left
      anchors.leftMargin: window.padX
      anchors.verticalCenter: parent.verticalCenter
      color: label.color
    }

    Text {
      id: label
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.leftMargin: window.padX + window.dotRoom
      anchors.right: parent.right
      anchors.rightMargin: window.padX
      anchors.verticalCenter: parent.verticalCenter
      text: window.caption
      elide: Text.ElideRight
      maximumLineCount: 1
      color: window.focused ? Commons.Color.background : window.tint
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      font.bold: window.focused
    }
  }
}
