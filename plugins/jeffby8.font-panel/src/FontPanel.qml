import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// A preview in a font and size: of the terminal, or with Tab of what the
// sessions list shows a session saying. Left and Right change the
// size, Up and Down the font, M takes the size the focused terminal was zoomed
// to, Enter keeps it as the default, T keeps it and opens a terminal to look
// at, A keeps it and brings the terminals already open to that size, Escape
// leaves it as it was.
PanelWindow {
  id: panel

  // { family, size, fonts }
  property var current: ({ family: "monospace", size: 9, fonts: [] })

  // For the sessions list's reading font rather than the terminal's. Tab
  // goes from one to the other.
  property bool reading: !!current.listShown
  readonly property var base: reading && current.reading ? current.reading : current

  // then: "" for nothing more, "try" to open a terminal, "all" to bring the
  // open ones to the size.
  signal kept(string family, real size, string then, bool reading)
  signal dismissed()

  readonly property var fonts: {
    var list = ((reading ? current.readingFonts : current.fonts) || []).slice()
    if (list.indexOf(base.family) < 0) list.unshift(base.family)
    return list
  }
  property int fontIndex: Math.max(0, fonts.indexOf(base.family))
  property real size: base.size
  readonly property string family: fonts[fontIndex] || base.family
  readonly property bool changed: family !== base.family || size !== base.size

  onReadingChanged: {
    fontIndex = Math.max(0, fonts.indexOf(base.family))
    size = base.size
  }

  readonly property real smallest: reading ? 11 : 6
  readonly property real largest: reading ? 30 : 22
  // The terminal's sizes are points at 96 to the inch; the list's are pixels.
  readonly property int pixels: reading ? Math.round(size) : Math.round(size * 96 / 72)
  // How many characters a line holds: half a screen, and a whole one.
  readonly property int padding: 28 + 4
  function columns(width) { return Math.max(0, Math.floor((width - padding) / Math.max(1, metrics.advanceWidth))) }

  readonly property var readingSample: [
    "› 這段要怎麼改比較好讀？",
    "",
    "改好了，重點有三個：",
    "",
    "1. 字放大，行距拉開，一行不要太寬。",
    "2. 重要的字用粗體，例如這次的 Super + U。",
    "3. English words, numbers 0123456789 and code like sum += x.price.",
    "",
    "調整到坐著看得舒服為止，Enter 存起來，面板馬上換。"
  ]

  readonly property var sample: [
    "> 幫我看一下這段哪裡壞掉",
    "",
    "● 找到了，問題在第 42 行：",
    "",
    "    const total = items.reduce((sum, x) => sum + x.price, 0)",
    "    if (total >= 1000) { applyDiscount(0.15) }",
    "",
    "  0123456789  il1I  O0o  {}[]()  -> => != <=",
    "  繁體中文測試：調整到看得舒服為止。"
  ]

  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "font-panel"

  TextMetrics {
    id: metrics
    font.family: panel.family
    font.pixelSize: panel.pixels
    text: "M"
  }

  MouseArea {
    anchors.fill: parent
    onClicked: panel.dismissed()
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(40), Style.space(860))
    height: Math.min(parent.height - Style.space(60), Style.space(520))
    color: Commons.Color.background
    border.width: Math.max(1, Style.space(2))
    border.color: Commons.Color.foreground

    MouseArea { anchors.fill: parent }

    Item {
      focus: true
      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        var step = panel.reading ? ((event.modifiers & Qt.ShiftModifier) ? 2 : 1) : ((event.modifiers & Qt.ShiftModifier) ? 1 : 0.5)
        if (event.key === Qt.Key_Escape) {
          panel.dismissed()
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          panel.reading = !panel.reading
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          panel.kept(panel.family, panel.size, "", panel.reading)
        } else if (event.key === Qt.Key_T && !panel.reading) {
          panel.kept(panel.family, panel.size, "try", false)
        } else if (event.key === Qt.Key_A && !panel.reading) {
          panel.kept(panel.family, panel.size, "all", false)
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Plus || event.key === Qt.Key_Equal || event.key === Qt.Key_L) {
          panel.size = Math.min(panel.largest, panel.size + step)
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Minus || event.key === Qt.Key_H) {
          panel.size = Math.max(panel.smallest, panel.size - step)
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
          panel.fontIndex = (panel.fontIndex + 1) % panel.fonts.length
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
          panel.fontIndex = (panel.fontIndex + panel.fonts.length - 1) % panel.fonts.length
        } else if (event.key === Qt.Key_M && !panel.reading && panel.current.zoomed > 0) {
          panel.size = Math.max(panel.smallest, Math.min(panel.largest, panel.current.zoomed))
        } else if (event.key === Qt.Key_0 || event.key === Qt.Key_Backspace) {
          panel.size = panel.base.size
          panel.fontIndex = Math.max(0, panel.fonts.indexOf(panel.base.family))
        }
        event.accepted = true
      }
    }

    // What is chosen, large, and what it was.
    Text {
      id: heading
      textFormat: Text.PlainText
      x: Style.space(24)
      y: Style.space(18)
      text: (panel.reading ? "對話面板　" : "終端機　") + panel.family + "  ·  " + panel.size
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }

    Text {
      textFormat: Text.PlainText
      anchors.left: heading.right
      anchors.leftMargin: Style.space(14)
      anchors.baseline: heading.baseline
      text: panel.changed ? "原本 " + panel.base.family + " · " + panel.base.size : "目前的設定"
      color: Util.alpha(Commons.Color.foreground, 0.5)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    Text {
      id: fits
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.rightMargin: Style.space(24)
      anchors.baseline: heading.baseline
      visible: !panel.reading
      text: "一行約 " + panel.columns(Math.round(panel.width / 2) - 24) + " 字（半個螢幕） / " + panel.columns(panel.width - 24) + " 字（整個螢幕）"
      color: Util.alpha(Commons.Color.foreground, 0.6)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    // The terminal, as it would look.
    Rectangle {
      id: preview
      x: Style.space(24)
      y: heading.y + heading.height + Style.space(14)
      width: parent.width - Style.space(48)
      height: parent.height - y - hint.height - Style.space(30)
      color: Util.alpha(Commons.Color.foreground, 0.05)
      border.width: 1
      border.color: Util.alpha(Commons.Color.foreground, 0.25)
      clip: true

      Column {
        x: 14
        y: 14

        Repeater {
          model: panel.reading ? panel.readingSample : panel.sample

          delegate: Text {
            required property string modelData

            textFormat: Text.PlainText
            text: modelData === "" ? " " : modelData
            color: Commons.Color.foreground
            font.family: panel.family
            font.pixelSize: panel.pixels
            lineHeight: panel.reading ? 1.5 : 1
          }
        }
      }
    }

    Text {
      id: hint
      textFormat: Text.PlainText
      x: Style.space(24)
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(14)
      text: panel.reading
        ? "← → 大小　↑ ↓ 字型　Enter 存起來，面板馬上換　0 還原　Tab 改終端機的　Esc 離開"
        : "← → 大小　↑ ↓ 字型　" + (panel.current.zoomed > 0 && panel.current.zoomed !== panel.current.size ? "M 照你剛剛放大的（約 " + panel.current.zoomed + "）　" : "") + "Enter 存成預設　A 存並套用到開著的　T 存並開一個看　0 還原　Tab 改對話面板的　Esc 離開"
      color: Util.alpha(Commons.Color.foreground, 0.5)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
}
