import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Every Claude Code session open, on any workspace, in a list: each in the
// colour its window's label has, with whether it is at work or waiting. Up and
// Down choose, Enter goes to the one chosen, Escape leaves.
PanelWindow {
  id: panel

  property var service: null
  // { address, title, workspace, busy, done, hue }
  property var sessions: []
  property int chosen: 0

  signal picked(string address)
  signal dismissed()

  readonly property int rowHeight: Style.font.body + Style.font.caption + Style.space(22)

  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "window-titles-sessions"

  // A click anywhere off the list leaves.
  MouseArea {
    anchors.fill: parent
    onClicked: panel.dismissed()
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(620))
    height: heading.height + list.height + Style.space(44)
    color: Util.alpha(Commons.Color.background, 0.97)
    border.width: Math.max(1, Style.space(2))
    border.color: Commons.Color.foreground

    MouseArea { anchors.fill: parent }

    Text {
      id: heading
      textFormat: Text.PlainText
      x: Style.space(20)
      y: Style.space(16)
      text: panel.sessions.length ? "對話" : "沒有開著的 Claude 對話"
      color: Util.alpha(Commons.Color.foreground, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }

    Item {
      id: keys
      focus: true
      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        var count = panel.sessions.length
        if (event.key === Qt.Key_Escape) {
          panel.dismissed()
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (count) panel.picked(panel.sessions[panel.chosen].address)
          else panel.dismissed()
        } else if (count && (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || event.key === Qt.Key_J)) {
          panel.chosen = (panel.chosen + 1) % count
        } else if (count && (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || event.key === Qt.Key_K)) {
          panel.chosen = (panel.chosen + count - 1) % count
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && event.key - Qt.Key_1 < count) {
          panel.picked(panel.sessions[event.key - Qt.Key_1].address)
        }
        event.accepted = true
      }
    }

    Column {
      id: list
      x: Style.space(12)
      y: heading.y + heading.height + Style.space(12)
      width: parent.width - Style.space(24)

      Repeater {
        model: panel.sessions

        delegate: Rectangle {
          id: row

          required property var modelData
          required property int index

          readonly property color tint: Qt.hsla(modelData.hue, 0.7, 0.66, 1)
          readonly property bool here: index === panel.chosen

          width: list.width
          height: panel.rowHeight
          color: here ? Util.alpha(row.tint, 0.22) : "transparent"

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: panel.chosen = row.index
            onClicked: panel.picked(row.modelData.address)
          }

          // The window's colour down the row's left edge.
          Rectangle {
            width: Style.space(5)
            height: parent.height - Style.space(12)
            radius: width / 2
            x: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
            color: row.tint
          }

          Text {
            id: name
            textFormat: Text.PlainText
            x: Style.space(24)
            y: Style.space(9)
            width: parent.width - x - state.width - Style.space(28)
            text: (row.index + 1) + "  " + row.modelData.title
            elide: Text.ElideRight
            maximumLineCount: 1
            color: row.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: row.here
          }

          Text {
            textFormat: Text.PlainText
            x: name.x
            y: name.y + name.height + Style.space(3)
            text: "工作區 " + row.modelData.workspace
            color: Util.alpha(Commons.Color.foreground, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          // At work, finished unwatched, or waiting.
          Rectangle {
            id: state
            anchors.right: parent.right
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            width: stateText.width + Style.space(16)
            height: stateText.height + Style.space(8)
            radius: height / 2
            color: row.modelData.busy ? row.tint : "transparent"
            border.width: 1
            border.color: row.tint

            Text {
              id: stateText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: row.modelData.busy ? "在跑" : row.modelData.done ? "✓ 做完了" : "等你"
              color: row.modelData.busy ? Commons.Color.background : row.tint
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: row.modelData.busy || row.modelData.done
            }
          }
        }
      }
    }
  }
}
