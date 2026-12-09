import QtQuick
import qs.Commons
import qs.Commons as Commons

// An analog wall clock for one zone: a dial with minute ticks and numerals,
// hour and minute hands, and a sweeping accent second hand. It keeps its own
// one-second tick, and only while `running`.
Column {
  id: face

  property bool running: false
  // The zone's distance from UTC, and how far the panel is scrubbed from now.
  property real offsetMinutes: 0
  property real scrubMinutes: 0
  property string label: ""
  property color foreground: Commons.Color.foreground
  property color dim: Qt.darker(foreground, 1.55)
  property color fainter: Qt.darker(foreground, 2.1)
  property string fontFamily: Style.font.family
  property real diameter: Style.space(168)

  property double nowMs: Date.now()
  // Seconds into the zone's day.
  readonly property real daySeconds: {
    var s = Math.floor((nowMs + (offsetMinutes + scrubMinutes) * 60000) / 1000) % 86400
    return s < 0 ? s + 86400 : s
  }
  readonly property bool night: daySeconds < 6 * 3600 || daySeconds >= 18 * 3600

  spacing: Style.space(8)

  onRunningChanged: if (running) nowMs = Date.now()

  Timer {
    interval: 1000
    running: face.running && face.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: face.nowMs = Date.now()
  }

  Item {
    id: dial
    anchors.horizontalCenter: parent.horizontalCenter
    width: face.diameter
    height: face.diameter

    readonly property real radius: width / 2

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: Qt.rgba(face.foreground.r, face.foreground.g, face.foreground.b, 0.05)
      border.width: Math.max(1, Style.space(2))
      border.color: face.dim
    }

    // Sixty ticks; every fifth is an hour mark.
    Repeater {
      model: 60

      Item {
        required property int index
        readonly property bool hour: index % 5 === 0
        anchors.fill: parent
        rotation: index * 6

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Style.space(6)
          width: Math.max(1, parent.hour ? Style.space(2) : 1)
          height: parent.hour ? Style.space(8) : Style.space(3)
          radius: width / 2
          color: parent.hour ? face.foreground : face.fainter
          antialiasing: true
        }
      }
    }

    Repeater {
      model: 12

      Text {
        required property int index
        readonly property real angle: (index + 1) * Math.PI / 6
        readonly property real reach: dial.radius - Style.space(24)
        x: dial.radius + Math.sin(angle) * reach - width / 2
        y: dial.radius - Math.cos(angle) * reach - height / 2
        textFormat: Text.PlainText
        text: Commons.I18n.formatNumber(index + 1)
        color: (index + 1) % 3 === 0 ? face.foreground : face.dim
        font.family: face.fontFamily
        font.pixelSize: Style.font.caption
        font.weight: (index + 1) % 3 === 0 ? Font.DemiBold : Font.Normal
      }
    }

    // Day or night in the zone, where a watch would carry its maker's name.
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: dial.radius + Style.space(22)
      textFormat: Text.PlainText
      text: face.night ? "\u{F0594}" : "\u{F0599}"
      color: face.dim
      font.family: face.fontFamily
      font.pixelSize: Style.font.body
    }

    Hand {
      angle: face.daySeconds / 120
      length: dial.radius * 0.5
      thickness: Style.space(5)
      color: face.foreground
    }

    Hand {
      angle: face.daySeconds / 10
      length: dial.radius * 0.74
      thickness: Style.space(3)
      color: face.foreground
    }

    Hand {
      angle: face.daySeconds * 6
      length: dial.radius * 0.8
      tail: dial.radius * 0.16
      thickness: Math.max(1, Style.space(1.5))
      color: Commons.Color.accent
      // A quick step each second, like a quartz movement.
      Behavior on angle {
        enabled: face.running && face.scrubMinutes === 0
        NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
      }
    }

    Rectangle {
      anchors.centerIn: parent
      width: Style.space(8)
      height: width
      radius: width / 2
      color: Commons.Color.accent
      antialiasing: true
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    visible: text !== ""
    textFormat: Text.PlainText
    text: face.label
    color: face.dim
    font.family: face.fontFamily
    font.pixelSize: Style.font.caption
  }

  component Hand: Item {
    property real angle: 0
    property real length: 0
    property real tail: 0
    property real thickness: 2
    property color color: face.foreground

    anchors.fill: parent
    rotation: angle

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      y: parent.height / 2 - parent.length
      width: parent.thickness
      height: parent.length + parent.tail
      radius: width / 2
      color: parent.color
      antialiasing: true
    }
  }
}
