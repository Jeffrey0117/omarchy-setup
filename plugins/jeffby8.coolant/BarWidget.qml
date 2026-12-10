import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The CPU's temperature on the bar, always: green while cool, amber as it
// nears the limit, and red once it has run hot for a while or one program has
// hogged the CPU, which is when there is something to deal with. A click
// opens a small terminal that says what it is and what to do about it, and
// Enter there agrees. monitor.py does the watching and only ever reports.
BarWidget {
  id: root
  moduleName: "jeffby8.coolant"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // "ok", "hot" (over the limit for a while) or "hog" (one program, for long).
  property string level: "ok"
  property int degrees: 0
  property int limit: 80
  property string reason: ""

  // Amber starts this far under the limit.
  readonly property int warmBand: 12
  readonly property color tint: root.level !== "ok" || root.degrees >= root.limit ? "#ff6b6b"
    : root.degrees >= root.limit - root.warmBand ? "#ffb36c" : "#6ce5b0"

  readonly property string monitorScript: Qt.resolvedUrl("monitor.py").toString().replace(/^file:\/\//, "")
  readonly property string askScript: Qt.resolvedUrl("coolant.sh").toString().replace(/^file:\/\//, "")

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function readAlert(line) {
    var alert = null
    try { alert = JSON.parse(line) } catch (error) { return }
    if (!alert || typeof alert !== "object") return
    root.level = alert.level === "hot" || alert.level === "hog" ? alert.level : "ok"
    root.degrees = typeof alert.temp === "number" ? Math.round(alert.temp) : 0
    root.limit = typeof alert.limit === "number" && alert.limit > 0 ? Math.round(alert.limit) : 80
    root.reason = typeof alert.reason === "string" ? alert.reason.slice(0, 120) : ""
  }

  Process {
    id: monitor
    command: ["python3", "-I", root.monitorScript]
    running: true
    stdout: SplitParser { onRead: function(line) { root.readAlert(line) } }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.degrees > 0 ? (root.level === "ok" ? "" : "\u{F0238} ") + root.degrees + "°" : ""
    foreground: root.tint
    useActiveColor: false
    tooltipText: root.level === "hot" ? strings.t("tooltip.hot").arg(Commons.I18n.formatNumber(root.degrees)).arg(root.reason)
      : root.level === "hog" ? strings.t("tooltip.hog").arg(root.reason)
      : strings.t("tooltip.ok").arg(Commons.I18n.formatNumber(root.degrees)).arg(Commons.I18n.formatNumber(root.limit))
    onPressed: function() {
      if (root.bar) root.bar.run(Util.shellQuote(root.askScript) + " ask")
    }
  }
}
