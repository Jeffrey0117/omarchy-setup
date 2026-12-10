import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// The row of keycaps: at the middle of the screen's bottom edge, over
// everything so a recording of a fullscreen app has it too, and only to be
// looked at. There is no window at all while no key is on show.
PanelWindow {
  id: window

  property var service: null

  readonly property var entries: service ? service.entries : []
  readonly property int capHeight: Style.space(42)
  // The side of the cap that shows below its face.
  readonly property int capDepth: Style.space(6)
  readonly property int capPad: Style.space(14)
  readonly property int capGap: Style.space(6)
  readonly property int entryGap: Style.space(18)
  readonly property int legendSize: Math.round(capHeight * 0.46)
  // Low enough to clear the line being typed at the foot of a terminal.
  readonly property int fromBottom: Style.space(10)
  // Glass caps: the face lets what is under it through, and only the rim and
  // the legend are solid, so the cap reads without hiding the screen.
  readonly property color face: Util.alpha(Commons.Color.foreground, 0.16)
  readonly property color side: Util.alpha(Commons.Color.foreground, 0.3)
  readonly property color rim: Util.alpha(Commons.Color.foreground, 0.75)
  readonly property color legend: Commons.Color.foreground
  readonly property color legendEdge: Commons.Color.background

  visible: entries.length > 0
  color: "transparent"
  implicitWidth: Math.max(1, row.implicitWidth)
  implicitHeight: capHeight + capDepth
  anchors { bottom: true }
  margins { bottom: window.fromBottom }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "keycaps"
  mask: Region {}

  component Keycap: Item {
    id: keycap
    property string legend: ""

    width: Math.max(window.capHeight, Math.ceil(text.implicitWidth) + window.capPad * 2)
    height: window.capHeight + window.capDepth

    Rectangle {
      anchors.fill: parent
      radius: Style.space(9)
      color: window.side
    }
    Rectangle {
      width: parent.width
      height: window.capHeight
      radius: Style.space(9)
      color: window.face
      border.width: Math.max(1, Style.space(1))
      border.color: window.rim

      Text {
        id: text
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: keycap.legend
        color: window.legend
        // An edge in the screen's own colour keeps the legend readable over
        // light and dark alike.
        style: Text.Outline
        styleColor: window.legendEdge
        font.family: Style.font.family
        font.pixelSize: window.legendSize
        font.bold: true
      }
    }
  }

  // The input language now in use: a state, not a key, so a solid pill in
  // a colour of its own for each language, told apart at a glance.
  component LanguageBadge: Item {
    id: badge
    property string language: "en"
    readonly property bool chinese: language === "zh"
    // Fixed colours, not the theme's: a theme's own colours can sit close
    // together, and these two must never be mistaken for each other.
    readonly property color fill: chinese ? "#f28c38" : "#4aa3f0"
    readonly property color ink: "#14161a"

    width: Math.ceil(label.implicitWidth) + window.capPad * 2 + Style.space(8)
    height: window.capHeight + window.capDepth

    Rectangle {
      width: parent.width
      height: window.capHeight
      radius: height / 2
      color: badge.fill
      border.width: Math.max(1, Style.space(2))
      border.color: badge.ink

      Text {
        id: label
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: badge.chinese ? "中文" : "EN"
        color: badge.ink
        font.family: Style.font.family
        font.pixelSize: window.legendSize
        font.bold: true
      }
    }
  }

  Component { id: keycapPart; Keycap {} }
  Component { id: languagePart; LanguageBadge {} }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: window.entryGap

    Repeater {
      model: window.entries

      delegate: Row {
        id: entry
        required property var modelData
        spacing: window.capGap

        Repeater {
          model: entry.modelData.caps
          delegate: Loader {
            required property string modelData
            readonly property bool language: modelData.indexOf("lang:") === 0
            sourceComponent: language ? languagePart : keycapPart
            onLoaded: {
              if (language) item.language = modelData.slice(5)
              else item.legend = modelData
            }
          }
        }

        // Pressed again and again: one set of caps and a count.
        Text {
          textFormat: Text.PlainText
          visible: entry.modelData.count > 1
          height: window.capHeight
          verticalAlignment: Text.AlignVCenter
          text: "×" + entry.modelData.count
          color: window.legend
          style: Text.Outline
          styleColor: window.legendEdge
          font.family: Style.font.family
          font.pixelSize: window.legendSize
          font.bold: true
        }
      }
    }
  }
}
