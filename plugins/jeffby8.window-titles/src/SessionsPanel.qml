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
// what is typed, or with nothing typed goes to the session. Ctrl + K brings
// up the rest: naming the session, closing its window, and showing the
// sessions closed lately, which Enter opens again. Escape leaves.
PanelWindow {
  id: panel

  property var service: null
  // { closed, address, id, title, named, where, last, reply, busy, done, hue }
  property var sessions: []
  property int chosen: 0
  // The session to start on, each time the list is brought up.
  property int start: 0
  // The list is made once and its window stays up from then on, seen through
  // and taking neither clicks nor keys while not on show: putting a window
  // up took near half a second on every opening. Each showing starts afresh.
  property bool shownNow: false
  Region { id: nowhere }
  mask: shownNow ? null : nowhere
  onShownNowChanged: {
    Qt.callLater(place)
    if (!shownNow) return
    chosen = start
    naming = false
    more = false
    sure = ""
    withClosed = false
    field.text = ""
    field.forceActiveFocus()
    view.toEnd()
  }
  // The keyboard is let go for a moment while something said is put into a
  // session's window, which has to hold it to take the paste.
  property bool yielding: false

  signal picked(var session)
  signal dismissed()
  signal renamed(var session, string name)
  signal said(var session, string text)
  signal closeAsked(var session)
  // The chosen session's answer has been on show long enough to be read.
  signal seen(var session)
  // Where on the desktop what the session says is shown, and in what colour:
  // for the scroll arrows to stand there. A width of 0 lets them go.
  signal placed(int x, int y, int width, int height, color tint)
  function place() {
    if (!shownNow) { placed(0, 0, 0, 0, tint); return }
    var corner = view.mapToItem(null, 0, 0)
    var left = panel.screen ? panel.screen.x : 0
    var top = panel.screen ? panel.screen.y : 0
    placed(Math.round(left + corner.x), Math.round(top + corner.y), Math.round(view.width), Math.round(view.height), tint)
  }
  onTintChanged: if (shownNow) Qt.callLater(place)

  // The closed ones are left out until asked for, unless nothing is open.
  property bool withClosed: false
  readonly property var shown: {
    var open = sessions.filter(function(one) { return !one.closed })
    return withClosed || open.length === 0 ? sessions : open
  }
  readonly property int closedCount: sessions.length - sessions.filter(function(one) { return !one.closed }).length
  readonly property int at: shown.length ? Math.min(Math.max(chosen, 0), shown.length - 1) : -1
  readonly property var session: at >= 0 ? shown[at] : null
  // Ctrl + K was pressed: the next key is one of the rarer things to do.
  property bool more: false
  readonly property color tint: !session || session.closed || session.kept ? Util.alpha(Commons.Color.foreground, 0.62) : Qt.hsla(session.hue, 0.7, 0.66, 1)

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
      if (!one.closed && one.busy && next[one.address || one.id] !== undefined) { delete next[one.address || one.id]; changed = true }
    }
    if (changed) sent = next
  }
  property real sentAt: 0
  property real now: 0
  // Not taken up by the session this long after: it likely never arrived.
  readonly property bool lost: waiting !== "" && now - sentAt > 20000
  readonly property string waiting: {
    if (!session || session.closed) return ""
    var text = sent[session.address || session.id] || ""
    if (!text) return ""
    var asked = String(session.last || "")
    return asked !== "" && text.replace(/\s+/g, " ").indexOf(asked.slice(0, 40)) === 0 ? "" : text
  }

  // What a session says is set for reading, not as a terminal: a text face
  // at a size to read from where one sits, lines apart, and no wider than is
  // comfortable to follow back to the start of the next. Code keeps its
  // fixed-width face, so it lines up.
  // Both are chosen in the font panel (Super + Y).
  property string readingFamily: "Noto Sans CJK TC"
  property int readingSize: 16
  readonly property int readingWidth: readingSize * 46

  // The lamps: at work, and answered.
  readonly property color lampWorking: "#f0c64a"
  readonly property color lampDone: "#5fd17a"
  readonly property int rowHeight: Style.font.body + Style.space(22)
  readonly property int listWidth: Style.space(300)

  function choose(step) {
    var count = shown.length
    if (!count) return
    chosen = (at + step + count) % count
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
    } else if (session.closed || text === "" || (session.kept && !session.tmux)) {
      picked(session)
    } else {
      var next = {}
      for (var key in sent) next[key] = sent[key]
      next[session.address || session.id] = text
      sent = next
      sentAt = Date.now()
      now = sentAt
      said(session, text)
      field.text = ""
    }
  }

  // The desktop is dimmed behind, which also hides the windows there
  // changing places for a moment when something is said.
  color: shownNow ? Qt.rgba(0, 0, 0, 0.55) : "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: !panel.shownNow || panel.yielding ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "window-titles-sessions"

  onYieldingChanged: if (!yielding) { field.text = ""; field.forceActiveFocus() }

  // A click anywhere off the card leaves.
  MouseArea {
    anchors.fill: parent
    enabled: panel.shownNow
    onClicked: panel.dismissed()
  }

  Rectangle {
    id: card
    visible: panel.shownNow
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(1220))
    height: Math.min(parent.height - Style.space(56), Style.space(700))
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
      model: panel.shown
      currentIndex: panel.at
      highlightFollowsCurrentItem: true
      highlightMoveDuration: 0
      highlight: Item {}

      delegate: Rectangle {
        id: row

        required property var modelData
        required property int index

        // A closed session has no window, and so no colour.
        readonly property color tint: modelData.closed || modelData.kept ? Util.alpha(Commons.Color.foreground, 0.62) : Qt.hsla(modelData.hue, 0.7, 0.66, 1)
        readonly property bool here: index === panel.at

        width: list.width
        height: panel.rowHeight
        color: here ? Util.alpha(row.tint, 0.22) : "transparent"

        MouseArea {
          anchors.fill: parent
          onClicked: { panel.chosen = row.index; panel.sure = ""; field.forceActiveFocus() }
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
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - x - state.width - Style.space(22)
          text: row.modelData.title
          elide: Text.ElideRight
          maximumLineCount: 1
          color: row.tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: row.here
        }

        // A lamp, the same for every session whatever its own colour: yellow
        // and breathing while at work, green and steady once it has answered
        // and not been looked at, unlit with nothing going on.
        Item {
          id: state
          readonly property bool working: !row.modelData.closed && !!row.modelData.busy
          readonly property bool answered: !row.modelData.closed && !row.modelData.busy && !!row.modelData.done
          anchors.right: parent.right
          anchors.rightMargin: Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          width: stateText.width + lamp.width + Style.space(7)
          height: stateText.height

          Text {
            id: stateText
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: row.modelData.closed ? "已關閉" : state.working ? "在跑" : state.answered ? "完成" : row.modelData.kept ? "背景" : ""
            color: state.working ? panel.lampWorking : state.answered ? panel.lampDone : Util.alpha(Commons.Color.foreground, 0.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: state.answered
          }

          Rectangle {
            id: lamp
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(11)
            height: width
            radius: width / 2
            color: state.working ? panel.lampWorking : state.answered ? panel.lampDone : "transparent"
            border.width: state.working || state.answered ? 0 : 1
            border.color: Util.alpha(Commons.Color.foreground, 0.3)

            SequentialAnimation on opacity {
              running: state.working
              loops: Animation.Infinite
              alwaysRunToEnd: true
              NumberAnimation { to: 0.3; duration: 700 }
              NumberAnimation { to: 1; duration: 700 }
            }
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
        width: parent.width - talkPlace.width - Style.space(12)
        text: panel.session ? panel.session.title : ""
        elide: Text.ElideRight
        maximumLineCount: 1
        color: panel.tint
        font.family: Style.font.family
        font.pixelSize: Math.round(Style.font.body * 1.35)
        font.bold: true
      }

      Text {
        id: talkPlace
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.baseline: talkTitle.baseline
        text: panel.session ? panel.session.where : ""
        color: Util.alpha(Commons.Color.foreground, 0.5)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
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
          width: Math.min(view.width, panel.readingWidth)
          spacing: Style.space(16)

          // What was asked.
          Rectangle {
            visible: !!panel.session && !panel.session.closed && !!panel.session.last
            width: parent.width
            height: asked.height + Style.space(18)
            color: Util.alpha(Commons.Color.foreground, 0.07)

            Text {
              id: asked
              textFormat: Text.PlainText
              x: Style.space(12)
              y: Style.space(9)
              width: parent.width - Style.space(24)
              wrapMode: Text.Wrap
              text: panel.session && panel.session.last ? "› " + panel.session.last : ""
              color: Util.alpha(Commons.Color.foreground, 0.85)
              font.family: panel.readingFamily
              font.pixelSize: panel.readingSize - 1
              lineHeight: 1.35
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
            font.family: panel.readingFamily
            font.pixelSize: panel.readingSize
            lineHeight: 1.5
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
              font.family: panel.readingFamily
              font.pixelSize: panel.readingSize - 1
            }
          }

          Text {
            visible: text !== ""
            textFormat: Text.PlainText
            text: !panel.session || panel.session.closed ? "" : panel.lost ? "好像沒送到，再送一次看看" : panel.waiting !== "" ? "送出中…" : panel.session.busy ? "● 在跑…" : ""
            color: panel.lost || panel.waiting !== "" ? panel.tint : panel.lampWorking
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
            : panel.session.kept && !panel.session.tmux ? "Enter 開一個視窗接回它"
            : panel.session.kept ? "跟它說…　留空按 Enter 開一個視窗看它"
            : panel.sure !== "" ? "還在跑，再按一次 Ctrl + K、X 才關"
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
          font.family: panel.readingFamily
          font.pixelSize: panel.readingSize

          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function(event) {
            var control = (event.modifiers & Qt.ControlModifier) !== 0
            var handled = true
            if (panel.more) {
              // One of the rarer things, by its letter; any other key backs out.
              panel.more = false
              if (event.key === Qt.Key_R && panel.session) {
                panel.naming = true
                field.text = panel.session.named ? panel.session.title : ""
              } else if (event.key === Qt.Key_X && panel.session && !panel.session.closed) {
                if (panel.session.busy && panel.sure !== (panel.session.address || panel.session.id)) {
                  panel.sure = panel.session.address || panel.session.id
                } else {
                  panel.sure = ""
                  panel.closeAsked(panel.session)
                }
              } else if (event.key === Qt.Key_H) {
                panel.withClosed = !panel.withClosed
              }
            } else if (event.key === Qt.Key_Escape) {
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
            } else if (control && event.key === Qt.Key_K) {
              panel.more = true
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
      text: panel.more
        ? "R 改名　　X 關掉這個視窗　　H " + (panel.withClosed ? "收起" : "顯示") + "已關閉的對話" + (panel.closedCount ? "（" + panel.closedCount + "）" : "") + "　　其他鍵返回"
        : "↑↓ 選　　Enter 送出，沒打字就前往　　Ctrl+K 更多　　Esc 離開"
      color: panel.more ? Commons.Color.foreground : Util.alpha(Commons.Color.foreground, 0.45)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  Timer { interval: 1500; running: !!panel.session && !!panel.session.done && !panel.session.busy; onTriggered: panel.seen(panel.session) }
  Timer { interval: 1000; running: panel.waiting !== ""; repeat: true; onTriggered: panel.now = Date.now() }

  Component.onCompleted: field.forceActiveFocus()
}
