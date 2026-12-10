import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Every Claude Code session open, on any workspace, in a list: each in the
// colour its window's label has, with whether it is at work or waiting. Up and
// Down choose, Enter goes to the one chosen, S says something to it without
// going there, R gives it a name of your own, X closes its window, Escape
// leaves.
PanelWindow {
  id: panel

  property var service: null
  // { closed, address, id, title, named, where, busy, done, hue }: the open
  // ones, then the ones closed lately, which Enter opens again.
  property var sessions: []
  property int chosen: 0

  signal picked(var session)
  signal dismissed()
  signal renamed(var session, string name)
  signal said(var session, string text)
  signal closeAsked(var session)

  // The session X was pressed on while it was at work: a second X closes it.
  property string sure: ""

  // Typing a name for the chosen session.
  property bool editing: false
  // What is being typed: a name for the session, or something to say to it.
  property bool saying: false

  readonly property int rowHeight: Style.font.body + Style.font.caption * 2 + Style.space(28)
  readonly property int mostRows: 7
  // The list stays this tall with few sessions, for the reply beside it.
  readonly property int leastRows: 6
  readonly property int listWidth: Style.space(440)
  // The chosen session, and what it last answered.
  readonly property var chosenSession: sessions.length > chosen && chosen >= 0 ? sessions[chosen] : null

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
    width: Math.min(parent.width - Style.space(40), Style.space(1180))
    height: heading.height + list.height + Style.space(44) + (panel.editing ? editor.height + Style.space(12) : hint.height + Style.space(10))
    color: Commons.Color.background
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
      focus: !panel.editing
      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        var count = panel.sessions.length
        if (event.key === Qt.Key_Escape) {
          panel.dismissed()
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (count) panel.picked(panel.sessions[panel.chosen])
          else panel.dismissed()
        } else if (count && (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || event.key === Qt.Key_J)) {
          panel.chosen = (panel.chosen + 1) % count
        } else if (count && (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || event.key === Qt.Key_K)) {
          panel.chosen = (panel.chosen + count - 1) % count
        } else if (event.key === Qt.Key_PageUp) {
          replyView.contentY = Math.max(0, replyView.contentY - replyView.height * 0.8)
        } else if (event.key === Qt.Key_PageDown) {
          replyView.contentY = Math.min(Math.max(0, replyView.contentHeight - replyView.height), replyView.contentY + replyView.height * 0.8)
        } else if (count && (event.key === Qt.Key_X || event.key === Qt.Key_Delete)) {
          var doomed = panel.sessions[panel.chosen]
          if (!doomed.closed) {
            if (doomed.busy && panel.sure !== doomed.address) {
              panel.sure = doomed.address
            } else {
              panel.sure = ""
              panel.closeAsked(doomed)
            }
          }
        } else if (count && (event.key === Qt.Key_S || event.key === Qt.Key_Space || event.key === Qt.Key_Slash) && !panel.sessions[panel.chosen].closed) {
          field.text = ""
          panel.saying = true
          panel.editing = true
          field.forceActiveFocus()
        } else if (count && (event.key === Qt.Key_R || event.key === Qt.Key_F2)) {
          field.text = panel.sessions[panel.chosen].named ? panel.sessions[panel.chosen].title : ""
          panel.saying = false
          panel.editing = true
          field.forceActiveFocus()
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && event.key - Qt.Key_1 < count) {
          panel.picked(panel.sessions[event.key - Qt.Key_1])
        }
        event.accepted = true
      }
    }

    ListView {
      id: list
      x: Style.space(12)
      y: heading.y + heading.height + Style.space(12)
      width: panel.listWidth
      height: Math.max(panel.leastRows, Math.min(panel.sessions.length, panel.mostRows)) * panel.rowHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      model: panel.sessions
      currentIndex: panel.chosen
      highlightFollowsCurrentItem: true
      highlightMoveDuration: 0
      highlight: Item {}

      delegate: Rectangle {
          id: row

          required property var modelData
          required property int index

          // A closed session has no window, and so no colour.
          readonly property color tint: modelData.closed ? Util.alpha(Commons.Color.foreground, 0.62) : Qt.hsla(modelData.hue, 0.7, 0.66, 1)
          readonly property bool here: index === panel.chosen

          width: list.width
          height: panel.rowHeight
          color: here ? Util.alpha(row.tint, 0.22) : "transparent"

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: panel.chosen = row.index
            onClicked: panel.picked(row.modelData)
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
            text: row.modelData.where
            color: Util.alpha(Commons.Color.foreground, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          // What was last asked of it.
          Text {
            textFormat: Text.PlainText
            x: name.x
            y: name.y + name.height + Style.font.caption + Style.space(8)
            width: name.width
            visible: text !== ""
            text: row.modelData.last ? "› " + row.modelData.last : ""
            elide: Text.ElideRight
            maximumLineCount: 1
            color: Util.alpha(Commons.Color.foreground, 0.42)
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
              text: panel.sure !== "" && panel.sure === row.modelData.address ? "還在跑，再按 X 關" : row.modelData.closed ? "已關閉" : row.modelData.busy ? "在跑" : row.modelData.done ? "✓ 做完了" : "等你"
              color: row.modelData.busy ? Commons.Color.background : row.tint
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: row.modelData.busy || row.modelData.done
            }
          }
        }
    }

    // What the chosen session last answered, its end in view: Page Up and
    // Page Down, or the wheel, move through it.
    Rectangle {
      id: replyPane
      x: list.x + list.width + Style.space(14)
      y: list.y
      width: parent.width - x - Style.space(14)
      height: list.height
      color: Util.alpha(Commons.Color.foreground, 0.05)
      border.width: 1
      border.color: Util.alpha(Commons.Color.foreground, 0.2)

      Flickable {
        id: replyView
        anchors.fill: parent
        anchors.margins: Style.space(12)
        clip: true
        contentHeight: replyText.height
        boundsBehavior: Flickable.StopAtBounds

        function toEnd() { contentY = Math.max(0, contentHeight - height) }
        onContentHeightChanged: toEnd()

        Text {
          id: replyText
          textFormat: Text.PlainText
          width: replyView.width
          wrapMode: Text.Wrap
          text: !panel.chosenSession ? ""
            : panel.chosenSession.closed ? "已關閉。Enter 把它接回來。"
            : panel.chosenSession.reply ? panel.chosenSession.reply
            : "還沒有回覆可以顯示。"
          color: panel.chosenSession && panel.chosenSession.reply ? Commons.Color.foreground : Util.alpha(Commons.Color.foreground, 0.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          lineHeight: 1.25
          onTextChanged: replyView.toEnd()
        }
      }
    }

    Text {
      id: hint
      visible: !panel.editing && panel.sessions.length > 0
      textFormat: Text.PlainText
      x: Style.space(20)
      y: list.y + list.height + Style.space(8)
      text: "↑↓ 選　Enter 前往，已關閉的會重開　S 丟一句話　R 改名　X 關掉視窗　PgUp PgDn 翻回覆　Esc 離開"
      color: Util.alpha(Commons.Color.foreground, 0.45)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    // A name of your own for the chosen session, shown on its label and here
    // in place of the one Claude gave it. Left empty, Claude's comes back.
    Rectangle {
      id: editor
      visible: panel.editing
      x: Style.space(12)
      y: list.y + list.height + Style.space(8)
      width: parent.width - Style.space(24)
      height: field.height + Style.space(16)
      color: "transparent"
      border.width: 1
      border.color: Commons.Color.foreground

      Text {
        id: fieldLabel
        textFormat: Text.PlainText
        x: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        text: panel.saying ? "跟它說" : "改名"
        color: Util.alpha(Commons.Color.foreground, 0.6)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      TextInput {
        id: field
        x: fieldLabel.x + fieldLabel.width + Style.space(10)
        width: parent.width - x - Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        maximumLength: panel.saying ? 2000 : 60
        color: Commons.Color.foreground
        selectionColor: Util.alpha(Commons.Color.foreground, 0.3)
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            panel.editing = false
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (panel.saying) {
              if (field.text.trim() !== "") panel.said(panel.sessions[panel.chosen], field.text.trim())
            } else {
              panel.renamed(panel.sessions[panel.chosen], field.text.trim())
            }
            panel.editing = false
            event.accepted = true
          }
        }
      }
    }
  }
}
