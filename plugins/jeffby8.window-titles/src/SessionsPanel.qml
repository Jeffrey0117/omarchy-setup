import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Every Claude Code session, as a place to talk to them from. On the left the
// sessions open on any workspace, each in the colour its window's label has,
// then the ones closed lately. On the right the chosen one: what was last
// asked of it and what it answered, and under that a line to type the next
// thing to say, as in the session itself.
//
// The keyboard stays in that line. Up and Down choose a session. Enter sends
// what is typed, or with nothing typed goes to the session, or opens a closed
// one again. Ctrl + R names the session, Ctrl + X closes its window, Page Up
// and Page Down move through the answer, Escape leaves.
PanelWindow {
  id: panel

  property var service: null
  // { closed, address, id, title, named, where, last, reply, busy, done, hue }
  property var sessions: []
  property int chosen: 0
  // Hidden for a moment while something said is put into a session's window,
  // which has to hold the keyboard to take it.
  property bool yielding: false

  signal picked(var session)
  signal dismissed()
  signal renamed(var session, string name)
  signal said(var session, string text)
  signal closeAsked(var session)

  readonly property var session: sessions.length > chosen && chosen >= 0 ? sessions[chosen] : null
  readonly property color tint: !session || session.closed ? Util.alpha(Commons.Color.foreground, 0.62) : Qt.hsla(session.hue, 0.7, 0.66, 1)

  // The line is taking a name for the session rather than something to say.
  property bool naming: false
  // The session Ctrl + X was pressed on while at work: once more closes it.
  property string sure: ""
  // What was said from here, by window, until the session's own record of
  // what it was last asked has caught up.
  property var sent: ({})
  // A session seen at work after something was said to it has taken it: its
  // record of what it was last asked is only written later.
  onSessionsChanged: {
    var next = {}
    var changed = false
    for (var key in sent) next[key] = sent[key]
    for (var i = 0; i < sessions.length; i++) {
      var one = sessions[i]
      if (!one.closed && one.busy && next[one.address] !== undefined) { delete next[one.address]; changed = true }
    }
    if (changed) sent = next
  }
  property real sentAt: 0
  property real now: 0
  // Not taken up by the session this long after: it likely never arrived.
  readonly property bool lost: waiting !== "" && now - sentAt > 20000
  readonly property string waiting: {
    if (!session || session.closed) return ""
    var text = sent[session.address] || ""
    if (!text) return ""
    var asked = String(session.last || "")
    return asked !== "" && text.replace(/\s+/g, " ").indexOf(asked.slice(0, 40)) === 0 ? "" : text
  }

  readonly property int rowHeight: Style.font.body + Style.font.caption * 2 + Style.space(28)
  readonly property int listWidth: Style.space(400)

  function choose(step) {
    var count = sessions.length
    if (!count) return
    chosen = (chosen + step + count) % count
    sure = ""
    naming = false
    field.text = ""
  }

  function enter() {
    if (!session) { dismissed(); return }
    var text = field.text.trim()
    if (naming) {
      renamed(session, text)
      naming = false
      field.text = ""
    } else if (session.closed || text === "") {
      picked(session)
    } else {
      var next = {}
      for (var key in sent) next[key] = sent[key]
      next[session.address] = text
      sent = next
      sentAt = Date.now()
      now = sentAt
      said(session, text)
      field.text = ""
    }
  }

  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  // Out of the way altogether meanwhile: a layer that is on show keeps the
  // keyboard, and what is pasted for the session lands back in this line.
  visible: !panel.yielding
  WlrLayershell.namespace: "window-titles-sessions"

  onYieldingChanged: if (!yielding) { field.text = ""; field.forceActiveFocus() }

  // A click anywhere off the card leaves.
  MouseArea {
    anchors.fill: parent
    onClicked: panel.dismissed()
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(1220))
    height: Math.min(parent.height - Style.space(70), Style.space(660))
    color: Commons.Color.background
    border.width: Math.max(1, Style.space(2))
    border.color: Commons.Color.foreground

    MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }

    Text {
      id: heading
      textFormat: Text.PlainText
      x: Style.space(20)
      y: Style.space(14)
      text: panel.sessions.length ? "對話" : "沒有開著的 Claude 對話"
      color: Util.alpha(Commons.Color.foreground, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }

    ListView {
      id: list
      x: Style.space(12)
      y: heading.y + heading.height + Style.space(10)
      width: panel.listWidth
      height: hint.y - y - Style.space(10)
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
          onClicked: { panel.chosen = row.index; field.forceActiveFocus() }
          onDoubleClicked: panel.picked(row.modelData)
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
          x: Style.space(22)
          y: Style.space(9)
          width: parent.width - x - state.width - Style.space(22)
          text: row.modelData.title
          elide: Text.ElideRight
          maximumLineCount: 1
          color: row.tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: row.here
        }

        Text {
          id: place
          textFormat: Text.PlainText
          x: name.x
          y: name.y + name.height + Style.space(3)
          width: parent.width - x - Style.space(10)
          text: row.modelData.where
          elide: Text.ElideRight
          maximumLineCount: 1
          color: Util.alpha(Commons.Color.foreground, 0.6)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        // What was last asked of it.
        Text {
          textFormat: Text.PlainText
          x: name.x
          y: place.y + place.height + Style.space(3)
          width: parent.width - x - Style.space(10)
          visible: text !== ""
          text: row.modelData.last ? "› " + row.modelData.last : ""
          elide: Text.ElideRight
          maximumLineCount: 1
          color: Util.alpha(Commons.Color.foreground, 0.42)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        // At work, finished unwatched, waiting, or closed.
        Rectangle {
          id: state
          anchors.right: parent.right
          anchors.rightMargin: Style.space(10)
          y: Style.space(8)
          width: stateText.width + Style.space(14)
          height: stateText.height + Style.space(6)
          radius: height / 2
          color: row.modelData.busy ? row.tint : "transparent"
          border.width: 1
          border.color: row.tint

          Text {
            id: stateText
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: row.modelData.closed ? "已關閉" : row.modelData.busy ? "在跑" : row.modelData.done ? "✓ 做完了" : "等你"
            color: row.modelData.busy ? Commons.Color.background : row.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: row.modelData.busy || row.modelData.done
          }
        }
      }
    }

    // The chosen session: its name, then what was asked and answered, its end
    // in view.
    Item {
      id: talk
      x: list.x + list.width + Style.space(16)
      y: list.y
      width: parent.width - x - Style.space(16)
      height: list.height

      Text {
        id: talkTitle
        textFormat: Text.PlainText
        width: parent.width
        text: panel.session ? panel.session.title : ""
        elide: Text.ElideRight
        maximumLineCount: 1
        color: panel.tint
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Rectangle {
        id: rule
        y: talkTitle.height + Style.space(8)
        width: parent.width
        height: Math.max(1, Style.space(2))
        color: Util.alpha(panel.tint, 0.5)
      }

      Flickable {
        id: view
        y: rule.y + rule.height + Style.space(10)
        width: parent.width
        height: entry.y - y - Style.space(10)
        clip: true
        contentHeight: words.height
        boundsBehavior: Flickable.StopAtBounds

        function toEnd() { contentY = Math.max(0, contentHeight - height) }
        function page(direction) {
          contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + direction * height * 0.8))
        }
        onContentHeightChanged: toEnd()

        Column {
          id: words
          width: view.width
          spacing: Style.space(12)

          // What was asked.
          Rectangle {
            visible: !!panel.session && !panel.session.closed && !!panel.session.last
            width: parent.width
            height: asked.height + Style.space(14)
            color: Util.alpha(Commons.Color.foreground, 0.07)

            Text {
              id: asked
              textFormat: Text.PlainText
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              wrapMode: Text.Wrap
              text: panel.session && panel.session.last ? "› " + panel.session.last : ""
              color: Util.alpha(Commons.Color.foreground, 0.85)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }

          // What it answered, set out as written: headings, lists, tables.
          Text {
            width: parent.width
            wrapMode: Text.Wrap
            textFormat: panel.session && !panel.session.closed && panel.session.reply ? Text.MarkdownText : Text.PlainText
            text: !panel.session ? ""
              : panel.session.closed ? "這個對話已經關閉。按 Enter 把它接回來。"
              : panel.session.reply ? panel.session.reply
              : "還沒有回覆可以顯示。"
            color: panel.session && !panel.session.closed && panel.session.reply ? Commons.Color.foreground : Util.alpha(Commons.Color.foreground, 0.5)
            linkColor: panel.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            lineHeight: 1.2
            onTextChanged: view.toEnd()
          }

          // What was just said from here, on its way.
          Rectangle {
            visible: panel.waiting !== ""
            width: parent.width
            height: saidText.height + Style.space(14)
            color: Util.alpha(panel.tint, 0.16)

            Text {
              id: saidText
              textFormat: Text.PlainText
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              wrapMode: Text.Wrap
              text: "› " + panel.waiting
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }

          Text {
            visible: !!panel.session && !panel.session.closed
            textFormat: Text.PlainText
            text: !panel.session ? "" : panel.lost ? "好像沒送到：它沒有收到這句，再送一次看看" : panel.waiting !== "" ? "送出中…" : panel.session.busy ? "● 在跑…" : panel.session.done ? "✓ 做完了" : "等你"
            color: panel.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
      }

      // The line to type in, as at the foot of a session.
      Rectangle {
        id: entry
        y: parent.height - height
        width: parent.width
        height: field.height + Style.space(20)
        color: "transparent"
        border.width: Math.max(1, Style.space(2))
        border.color: panel.naming ? Commons.Color.foreground : panel.tint

        Text {
          id: prompt
          textFormat: Text.PlainText
          x: Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          text: panel.naming ? "改名" : "›"
          color: panel.naming ? Util.alpha(Commons.Color.foreground, 0.7) : panel.tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          x: field.x
          anchors.verticalCenter: parent.verticalCenter
          visible: field.text === "" && field.preeditText === ""
          text: !panel.session ? ""
            : panel.naming ? "給這個對話取個名字，留空就用回 Claude 取的"
            : panel.session.closed ? "Enter 把它接回來"
            : panel.sure !== "" ? "還在跑，再按一次 Ctrl + X 才關"
            : "跟它說…　留空按 Enter 前往"
          color: Util.alpha(Commons.Color.foreground, 0.38)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        TextInput {
          id: field
          x: prompt.x + prompt.width + Style.space(10)
          width: parent.width - x - Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          focus: true
          clip: true
          maximumLength: panel.naming ? 60 : 2000
          color: Commons.Color.foreground
          selectionColor: Util.alpha(Commons.Color.foreground, 0.3)
          font.family: Style.font.family
          font.pixelSize: Style.font.body

          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function(event) {
            var control = (event.modifiers & Qt.ControlModifier) !== 0
            var handled = true
            if (event.key === Qt.Key_Escape) {
              if (panel.naming) { panel.naming = false; field.text = "" }
              else if (field.text !== "") field.text = ""
              else panel.dismissed()
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              panel.enter()
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
              panel.choose(1)
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
              panel.choose(-1)
            } else if (event.key === Qt.Key_PageUp) {
              view.page(-1)
            } else if (event.key === Qt.Key_PageDown) {
              view.page(1)
            } else if (control && event.key === Qt.Key_R && panel.session) {
              panel.naming = true
              field.text = panel.session.named ? panel.session.title : ""
            } else if (control && event.key === Qt.Key_X && panel.session && !panel.session.closed) {
              if (panel.session.busy && panel.sure !== panel.session.address) {
                panel.sure = panel.session.address
              } else {
                panel.sure = ""
                panel.closeAsked(panel.session)
              }
            } else {
              handled = false
            }
            event.accepted = handled
          }
        }
      }
    }

    Text {
      id: hint
      textFormat: Text.PlainText
      x: Style.space(20)
      y: parent.height - height - Style.space(12)
      text: "↑↓ 選對話　打字後 Enter 送出　留空 Enter 前往，已關閉的會重開　Ctrl+R 改名　Ctrl+X 關掉視窗　PgUp PgDn 翻回覆　Esc 離開"
      color: Util.alpha(Commons.Color.foreground, 0.45)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  Timer { interval: 1000; running: panel.waiting !== ""; repeat: true; onTriggered: panel.now = Date.now() }

  Component.onCompleted: field.forceActiveFocus()
}
