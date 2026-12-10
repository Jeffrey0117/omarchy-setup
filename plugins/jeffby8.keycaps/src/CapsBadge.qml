import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Beside the box a password is typed into (the shell's polkit prompt), to its
// left: whether Caps Lock is on, since the password itself shows as dots. It
// is there only while that prompt is, and only then is Caps Lock asked after.
PanelWindow {
  id: badge

  // The prompt's layer, as Hyprland names it when it opens and closes.
  readonly property string promptLayer: "omarchy-polkit"
  property bool prompting: false
  property bool capsOn: false
  // The prompt's card is centred and about this wide; the badge sits clear of it.
  readonly property int cardWidth: Style.space(310)
  readonly property int side: Style.space(60)
  readonly property int gap: Style.space(14)

  visible: prompting
  color: "transparent"
  implicitWidth: side
  implicitHeight: side
  anchors { top: true; left: true }
  margins {
    left: Math.max(0, Math.round((screen ? screen.width : 0) / 2 - cardWidth / 2 - gap - side))
    top: Math.max(0, Math.round((screen ? screen.height : 0) / 2 - side / 2))
  }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "keycaps-capslock"
  mask: Region {}

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name !== "openlayer" && name !== "closelayer") return
      if (String(event.data).trim() !== badge.promptLayer) return
      badge.prompting = name === "openlayer"
      if (badge.prompting) ask.running = true
    }
  }

  Timer {
    interval: 300
    repeat: true
    running: badge.prompting
    onTriggered: if (!ask.running) ask.running = true
  }

  Process {
    id: ask
    command: ["sh", "-c", "hyprctl -j devices | jq -r '[.keyboards[] | select(.capsLock)] | length'"]
    stdout: StdioCollector { onStreamFinished: badge.capsOn = parseInt(String(text).trim(), 10) > 0 }
  }

  Rectangle {
    anchors.fill: parent
    radius: Style.space(12)
    color: badge.capsOn ? "#ffb36c" : Util.alpha(Commons.Color.background, 0.85)
    border.width: Math.max(1, Style.space(2))
    border.color: badge.capsOn ? "#ffb36c" : Util.alpha(Commons.Color.foreground, 0.35)

    Column {
      anchors.centerIn: parent
      spacing: 0
      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        text: badge.capsOn ? "A" : "a"
        color: badge.capsOn ? "#0f1720" : Util.alpha(Commons.Color.foreground, 0.6)
        font.family: Style.font.family
        font.pixelSize: Style.space(26)
        font.bold: true
      }
      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        text: badge.capsOn ? "CAPS" : "caps off"
        color: badge.capsOn ? "#0f1720" : Util.alpha(Commons.Color.foreground, 0.5)
        font.family: Style.font.family
        font.pixelSize: Style.space(9)
        font.bold: true
      }
    }
  }
}
