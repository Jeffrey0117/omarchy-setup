import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Keys.js" as Keys
import "History.js" as History

// The keys that are easy to press without meaning to: modifiers, shortcuts,
// and function and media keys, but not ordinary typing.
//
// They are kept as a record of the last presses, to look back at when
// something happened and it is not clear what was pressed: `omarchy-shell
// keycaps history`. And they can be shown as they are pressed, as keycaps at
// the bottom of the screen: `omarchy-shell keycaps toggle`.
//
// The keys are read by showmethekey-cli, which needs root to see the keyboard
// from outside the focused window. It is started with the shell, so the
// password is asked for once, at login, and the record is being kept when it
// is wanted. Nothing is written down: the record lives in this process and
// goes with it.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Whether keys are being read.
  property bool active: false
  // Whether they are shown as they are pressed.
  property bool displayed: false
  // The record, oldest first: { t, caps, count }.
  property var history: []
  property bool historyShown: false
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

  // A press worth keeping: into the record, and onto the screen if presses
  // are being shown. While the record is open nothing is added to it: what is
  // pressed then is pressed to read or close it.
  function pressed(caps) {
    if (!root.historyShown) root.history = History.add(root.history, caps, Date.now())
    if (root.displayed) root.show(caps)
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
        root.pressed([Keys.label(event.key)])
      }
      return
    }
    if (!event.pressed) return
    root.loneModifier = ""
    if (Keys.worthShowing(root.holding, event.key)) root.pressed(Keys.chord(root.holding, event.key))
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

  // Turns the showing of presses on and off; the reading goes on either way.
  function setDisplayed(on) {
    root.displayed = on
    root.show([on ? "Keys on" : "Keys off"])
    if (on) root.start()
  }

  function toggleHistory() {
    if (root.historyShown) { root.historyShown = false; return }
    // Less the shortcut that asked for it.
    root.history = History.withoutOpener(root.history, Date.now(), 600)
    root.historyShown = true
    root.start()
  }

  // Started a little after the shell, once its password dialog can answer.
  // The dialog not being there yet is tried again; the password being turned
  // down is not, and the next toggle or look at the record asks afresh.
  property int startTries: 0
  Timer { id: startSoon; interval: 4000; running: true; onTriggered: root.start() }

  Timer { id: linger; interval: root.lingerTime; onTriggered: root.entries = [] }

  Process {
    id: reader
    command: ["sh", "-c", "omarchy-shell -q omarchy.polkit expect showmethekey-cli 'Keycaps needs to read the keyboard to show the keys you press'; exec pkexec showmethekey-cli"]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        // The first line out means the password was given and keys are coming.
        root.active = true
        root.readLine(line)
      }
    }
    onExited: function(exitCode) {
      var wasActive = root.active
      root.active = false
      root.holding = ({})
      // 127 is pkexec finding nobody to ask.
      if (!wasActive && exitCode === 127 && root.startTries < 3) {
        root.startTries++
        startSoon.interval = 6000
        startSoon.restart()
      }
    }
  }

  Component.onDestruction: if (reader.running) reader.write("stop\n")

  ShellIpc {
    target: "keycaps"
    function toggle(): string { root.setDisplayed(!root.displayed); return root.displayed ? "on" : "off" }
    function on(): string { root.setDisplayed(true); return "on" }
    function off(): string { root.setDisplayed(false); return "off" }
    function history(): string { root.toggleHistory(); return root.historyShown ? "shown" : "hidden" }
    function state(): string {
      return JSON.stringify({ reading: root.active ? "yes" : reader.running ? "starting" : "no", displayed: root.displayed, kept: root.history.length })
    }
    // Takes a line as if showmethekey-cli had sent it, to try the keycaps and
    // the record without the password.
    function feed(line: string): string { root.readLine(line); return "ok" }
    function historyState(): string { return JSON.stringify(root.history) }
  }

  LazyLoader {
    active: root.historyShown

    HistoryPanel {
      history: root.history
      reading: root.active
      onDismissed: root.historyShown = false
    }
  }

  KeycapsWindow { service: root }
}
