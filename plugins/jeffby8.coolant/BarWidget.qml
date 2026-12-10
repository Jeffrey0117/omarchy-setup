import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A light on the bar that is only there when the machine has run hot for a
// while or one program has hogged the CPU: nothing shows otherwise. A click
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
  property string reason: ""

  readonly property string monitorScript: Qt.resolvedUrl("monitor.py").toString().replace(/^file:\/\//, "")
  readonly property string askScript: Qt.resolvedUrl("coolant.sh").toString().replace(/^file:\/\//, "")

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function readAlert(line) {
    var alert = null
    try { alert = JSON.parse(line) } catch (error) { return }
    if (!alert || typeof alert !== "object") return
    root.level = alert.level === "hot" || alert.level === "hog" ? alert.level : "ok"
    root.degrees = typeof alert.temp === "number" ? Math.round(alert.temp) : 0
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
    text: root.level === "ok" ? "" : "\u{F0238}"
    active: root.level !== "ok"
    tooltipText: root.level === "hot" ? strings.t("tooltip.hot").arg(Commons.I18n.formatNumber(root.degrees)).arg(root.reason)
      : root.level === "hog" ? strings.t("tooltip.hog").arg(root.reason) : ""
    onPressed: function() {
      if (root.bar) root.bar.run(Util.shellQuote(root.askScript) + " ask")
    }
  }
}
