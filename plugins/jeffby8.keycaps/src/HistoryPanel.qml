import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "History.js" as History

// The record of presses, newest first, each with how long ago: to look back
// at when something happened and it is not clear what was pressed. Up and
// Down scroll, Escape or a click outside closes.
PanelWindow {
  id: panel

  // Oldest first: { t, caps, count }.
  property var history: []
  // Whether the keyboard is being read, so the record is being added to.
  property bool reading: false

  signal dismissed()

  readonly property int most: 30
  readonly property var rows: history.slice(-most).reverse()
  property double now: Date.now()
  readonly property int rowHeight: Style.space(32)
  readonly property int capHeight: Style.space(22)

  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "keycaps-history"

  Timer { interval: 1000; running: true; repeat: true; onTriggered: panel.now = Date.now() }

  MouseArea {
    anchors.fill: parent
    onClicked: panel.dismissed()
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(460))
    height: Math.min(parent.height - Style.space(80), heading.height + list.contentHeight + hint.height + Style.space(70))
    color: Commons.Color.background
    border.width: Math.max(1, Style.space(2))
    border.color: Commons.Color.foreground

    MouseArea { anchors.fill: parent }

    Item {
      focus: true
      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        var furthest = Math.max(0, list.contentHeight - list.height)
        if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
          list.contentY = Math.min(furthest, list.contentY + panel.rowHeight * 3)
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
          list.contentY = Math.max(0, list.contentY - panel.rowHeight * 3)
        } else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Q) {
          panel.dismissed()
        }
        event.accepted = true
      }
    }

    Text {
      id: heading
      textFormat: Text.PlainText
      x: Style.space(22)
      y: Style.space(16)
      text: "最近按的特殊鍵"
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }

    Text {
      textFormat: Text.PlainText
      anchors.left: heading.right
      anchors.leftMargin: Style.space(12)
      anchors.baseline: heading.baseline
      text: panel.reading ? "修飾鍵、組合鍵、功能鍵；一般打字不記" : "還沒在讀鍵盤：輸入密碼後才開始記"
      color: panel.reading ? Util.alpha(Commons.Color.foreground, 0.5) : Commons.Color.urgent
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    Text {
      textFormat: Text.PlainText
      visible: panel.rows.length === 0
      anchors.centerIn: list
      text: panel.reading ? "還沒有按過" : ""
      color: Util.alpha(Commons.Color.foreground, 0.5)
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }

    ListView {
      id: list
      x: Style.space(22)
      y: heading.y + heading.height + Style.space(14)
      width: parent.width - Style.space(44)
      height: parent.height - y - hint.height - Style.space(28)
      clip: true
      interactive: true
      boundsBehavior: Flickable.StopAtBounds
      model: panel.rows

      delegate: Item {
        id: row
        required property var modelData

        width: list.width
        height: panel.rowHeight

        Text {
          id: when
          textFormat: Text.PlainText
          width: Style.space(84)
          anchors.verticalCenter: parent.verticalCenter
          text: History.ago(row.modelData.t, panel.now)
          color: Util.alpha(Commons.Color.foreground, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Row {
          anchors.left: when.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(4)

          Repeater {
            model: row.modelData.caps

            delegate: Rectangle {
              required property string modelData

              width: Math.max(panel.capHeight, Math.ceil(legend.implicitWidth) + Style.space(14))
              height: panel.capHeight
              radius: Style.space(5)
              color: Util.alpha(Commons.Color.foreground, 0.12)
              border.width: Math.max(1, Style.space(1))
              border.color: Util.alpha(Commons.Color.foreground, 0.55)

              Text {
                id: legend
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: parent.modelData
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: row.modelData.count > 1
            height: panel.capHeight
            verticalAlignment: Text.AlignVCenter
            text: "×" + row.modelData.count
            color: Util.alpha(Commons.Color.foreground, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
        }
      }
    }

    Text {
      id: hint
      textFormat: Text.PlainText
      x: Style.space(22)
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(12)
      text: "↑ ↓ 捲動　Esc 離開　·　只存在記憶體，重開機就清空"
      color: Util.alpha(Commons.Color.foreground, 0.5)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
}
