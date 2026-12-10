import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// The row of keycaps: at the middle of the screen's top edge, under the bar, over
// everything so a recording of a fullscreen app has it too, and only to be
// looked at. There is no window at all while no key is on show.
PanelWindow {
  id: window

  property var service: null

  readonly property var entries: service ? service.entries : []
  readonly property int capHeight: Style.space(28)
  // The side of the cap that shows below its face.
  readonly property int capDepth: Style.space(4)
  readonly property int capPad: Style.space(9)
  readonly property int capGap: Style.space(4)
  readonly property int entryGap: Style.space(12)
  // Just under the bar, clear of the line being typed at the foot of a terminal.
  readonly property int fromTop: Style.bar.sizeHorizontal + Style.space(12)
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
  anchors { top: true }
  margins { top: window.fromTop }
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
      radius: Style.space(6)
      color: window.side
    }
    Rectangle {
      width: parent.width
      height: window.capHeight
      radius: Style.space(6)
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
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
    }
  }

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
          delegate: Keycap {
            required property string modelData
            legend: modelData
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
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
      }
    }
  }
}
