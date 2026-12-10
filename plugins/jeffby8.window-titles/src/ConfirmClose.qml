import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Asked when Super + W lands on a window holding a Claude Code session kept
// in tmux: closing the window alone would leave the session running unseen.
// Enter ends the session, and its window goes with it. B closes only the
// window, the session going on in the background. Any other key backs out.
PanelWindow {
  id: asker

  // { address, tmux, title, busy }, or null while nothing is asked.
  property var asked: null

  signal ended(var asked)
  signal hidden(var asked)
  signal dismissed()

  visible: !!asked
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: asked ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  WlrLayershell.namespace: "window-titles-confirm-close"

  onAskedChanged: if (asked) keys.forceActiveFocus()

  MouseArea { anchors.fill: parent; onClicked: asker.dismissed() }

  Rectangle {
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(520))
    height: column.height + Style.space(40)
    color: Commons.Color.background
    border.width: Math.max(1, Style.space(2))
    border.color: Commons.Color.foreground

    MouseArea { anchors.fill: parent }

    Item {
      id: keys
      focus: true
      Keys.onPressed: function(event) {
        var taken = asker.asked
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) asker.ended(taken)
        else if (event.key === Qt.Key_B) asker.hidden(taken)
        else asker.dismissed()
        event.accepted = true
      }
    }

    Column {
      id: column
      x: Style.space(22)
      y: Style.space(20)
      width: parent.width - Style.space(44)
      spacing: Style.space(10)

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: "真的要關掉這個對話嗎？"
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Math.round(Style.font.body * 1.25)
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        elide: Text.ElideRight
        text: asker.asked ? (asker.asked.title || "Claude Code") + (asker.asked.busy ? "　● 還在跑" : "") : ""
        color: Util.alpha(Commons.Color.foreground, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        topPadding: Style.space(6)
        text: "Enter 關掉　　B 只關視窗，留在背景　　其他鍵取消"
        color: Util.alpha(Commons.Color.foreground, 0.75)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }
}
