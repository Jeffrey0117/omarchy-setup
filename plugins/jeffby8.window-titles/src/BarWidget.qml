import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The sessions list (Super + U) on the bar: a lamp and a number. Lit green
// with how many sessions have finished and not been read; else amber with
// how many are at work; else unlit. A click brings the list up.
BarWidget {
  id: root
  moduleName: "jeffby8.window-titles"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar && bar.shell ? bar.shell.serviceFor("jeffby8.window-titles") : null
  readonly property var tally: service && service.tally ? service.tally : ({ finished: 0, working: 0 })
  property int finished: tally.finished
  property int working: tally.working
  // A Nerd Font glyph: an inbox.
  readonly property string glyphEmpty: "\u{F0687}"
  readonly property string glyphFull: "\u{F0687}"

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.finished > 0 ? root.glyphFull + " " + root.finished
      : root.working > 0 ? root.glyphEmpty + " " + root.working
      : root.glyphEmpty
    useActiveColor: false
    foreground: root.finished > 0 ? "#5fd17a" : root.working > 0 ? "#f0c64a" : (root.bar ? root.bar.barForeground : Commons.Color.foreground)
    dimmed: root.finished === 0 && root.working === 0
    tooltipText: root.finished > 0 ? root.finished + " 個做完還沒看" + (root.working > 0 ? "，" + root.working + " 個在跑" : "")
      : root.working > 0 ? root.working + " 個在跑" : "對話（Super + U）"
    onPressed: function(mouseButton) { if (root.bar) root.bar.run("omarchy-shell window-titles sessions") }
  }
}
