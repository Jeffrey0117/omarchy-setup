import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Keys.js" as Keys

// Shows the key just pressed as keycaps at the bottom of the screen, for a screen recording or to be sure of what was pressed: modifiers,
// shortcuts, and function and media keys, but not ordinary typing. Off until
// turned on with `omarchy-shell keycaps toggle`, since it shows every key,
// passwords too. The keys are read by showmethekey-cli, which needs root to
// see the keyboard from outside the focused window and so asks for the
// password each time this starts.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Whether keys are being shown.
  property bool active: false
  // The press on show, as a list of one: its caps, pressed together.
  property var entries: []
  property int nextId: 0
  // How long the press stays once nothing else is pressed.
  readonly property int lingerTime: 1200

  // Modifiers held down, by name, each with the keys holding it.
  property var holding: ({})
  // A modifier pressed with nothing since: shown by itself if it is let go
  // that way, as a tap on Super is.
  property string loneModifier: ""

  // Only the latest press is on show: it takes the place of the one before,
  // rather than joining a row of them, which read as a history of keys.
  function show(caps) {
    root.entries = [{ id: root.nextId++, caps: caps, count: 1 }]
    linger.restart()
  }

  function keyEvent(event) {
    var modifier = Keys.modifier(event.key)
    if (modifier) {
      var holders = Object.assign({}, root.holding[modifier] || {})
      if (event.pressed) holders[event.key] = true
      else delete holders[event.key]
      var next = Object.assign({}, root.holding)
      next[modifier] = holders
      root.holding = next
      if (event.pressed) root.loneModifier = event.key
      else if (root.loneModifier === event.key) {
        root.loneModifier = ""
        root.show([Keys.label(event.key)])
      }
      return
    }
    if (!event.pressed) return
    root.loneModifier = ""
    if (Keys.worthShowing(root.holding, event.key)) root.show(Keys.chord(root.holding, event.key))
  }

  function readLine(line) {
    var event = Keys.parse(line)
    if (event) root.keyEvent(event)
  }

  function start() {
    if (reader.running) return
    root.holding = ({})
    root.loneModifier = ""
    reader.running = true
  }

  function stop() {
    if (!reader.running) return
    // The reader runs as root, out of reach of a signal from here; it leaves
    // when told to on its input.
    reader.write("stop\n")
    root.active = false
    root.entries = []
    root.show(["Keys off"])
  }

  Timer { id: linger; interval: root.lingerTime; onTriggered: root.entries = [] }

  Process {
    id: reader
    command: ["sh", "-c", "omarchy-shell -q omarchy.polkit expect showmethekey-cli 'Keycaps needs to read the keyboard to show the keys you press'; exec pkexec showmethekey-cli"]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        // The first line out means the password was given and keys are coming.
        if (!root.active) {
          root.active = true
          root.show(["Keys on"])
        }
        root.readLine(line)
      }
    }
    onExited: {
      root.active = false
      root.holding = ({})
    }
  }

  Component.onDestruction: if (reader.running) reader.write("stop\n")

  ShellIpc {
    target: "keycaps"
    function toggle(): string {
      if (reader.running) { root.stop(); return "off" }
      root.start()
      return "starting"
    }
    function on(): string { root.start(); return "starting" }
    function off(): string { root.stop(); return "off" }
    function state(): string { return root.active ? "on" : reader.running ? "starting" : "off" }
    // Shows a line as if showmethekey-cli had sent it, to look at the keycaps
    // without the password.
    function feed(line: string): string { root.readLine(line); return "ok" }
  }

  KeycapsWindow { service: root }
}
