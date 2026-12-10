import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// The font panel: the terminal's font and size, or the sessions list's
// reading font, chosen by eye from a preview and kept. Opened with
// `omarchy-shell font-panel toggle`; over the sessions list it starts on the
// list's font.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool shown: false
  // What the terminal's config says now, and the fixed-width fonts installed.
  property var current: ({ family: "monospace", size: 9, fonts: [] })
  readonly property string helper: Qt.resolvedUrl("../helper/font").toString().replace("file://", "")

  Process {
    id: reader
    command: [root.helper, "get"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text)
          if (parsed && parsed.family) root.current = parsed
        } catch (error) {}
        root.shown = true
      }
    }
  }

  function keep(family, size, thenTry, reading) {
    root.shown = false
    if (reading) {
      Quickshell.execDetached([root.helper, "set-reading", family, String(size)])
      return
    }
    var command = "\"$0\" set \"$1\" \"$2\""
    if (thenTry) command += " && \"$0\" try"
    Quickshell.execDetached(["sh", "-c", command, root.helper, family, String(size)])
    Quickshell.execDetached(["omarchy-notification-send", "-g", "", "終端機字體：" + family + " · " + size,
      "新開的終端機會用這個；開著的要關掉重開"])
  }

  LazyLoader {
    active: root.shown

    FontPanel {
      current: root.current
      onKept: function(family, size, thenTry, reading) { root.keep(family, size, thenTry, reading) }
      onDismissed: root.shown = false
    }
  }

  ShellIpc {
    target: "font-panel"
    function toggle(): string {
      if (root.shown) { root.shown = false; return "hidden" }
      if (!reader.running) reader.running = true
      return "shown"
    }
    function state(): string { return JSON.stringify({ shown: root.shown, current: root.current }) }
  }
}
