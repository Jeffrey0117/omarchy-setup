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

  // The input method in use, shown when it changes while keys are on show:
  // beside the Shift that changed it, or alone when something else did.
  readonly property string inputMethod: String((InputMethodState.state || {}).current || "")
  property double loneShiftAt: 0

  // Not a key but a state, so it goes out marked and the window draws it as
  // a coloured badge rather than a keycap.
  function languageCap() {
    return root.inputMethod.indexOf("keyboard-") === 0 ? "lang:en" : "lang:zh"
  }

  onInputMethodChanged: {
    if (!root.active || root.inputMethod === "") return
    var afterShift = Date.now() - root.loneShiftAt < 600
    root.show(afterShift ? ["Shift", root.languageCap()] : [root.languageCap()])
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
        if (modifier === "shift") root.loneShiftAt = Date.now()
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

  // The readers there already, before this one starts: one left behind by a
  // shell that went away is not this one coming on.
  property int readersBefore: 0

  function start() {
    if (reader.running || countBefore.running) return
    root.holding = ({})
    root.loneModifier = ""
    countBefore.running = true
  }

  function readerCount(text) {
    var count = parseInt(String(text).trim(), 10)
    return isNaN(count) ? 0 : count
  }

  Process {
    id: countBefore
    command: ["sh", "-c", "pgrep -f -x '(/usr/bin/)?showmethekey-cli' | wc -l"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.readersBefore = root.readerCount(text)
        reader.running = true
      }
    }
  }

  function stop() {
    if (!reader.running) return
    // The reader runs as root, out of reach of a signal from here; it leaves
    // when told to on its input.
    reader.write("stop\n")
    root.run(root.markCommand + "rm -f \"$f\"")
    root.active = false
    root.entries = []
    root.show(["Keys off"])
  }

  Timer { id: linger; interval: root.lingerTime; onTriggered: root.entries = [] }

  Process {
    id: reader
    // The reader runs as root and does not leave when its input closes, so a
    // shell that restarted used to leave it running, out of reach. The cat
    // ahead of it ends when the shell does, and "stop" then follows it in.
    command: ["sh", "-c", "omarchy-shell -q omarchy.polkit expect showmethekey-cli 'Keycaps needs to read the keyboard to show the keys you press'; (cat; echo stop) | pkexec showmethekey-cli"]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        // A line out also means the password was given and keys are coming.
        root.turnedOn()
        root.readLine(line)
      }
    }
    onExited: {
      root.active = false
      root.holding = ({})
    }
  }

  // showmethekey-cli says nothing until a key is pressed, so "Keys on" would
  // wait for one. Once the password is given pkexec becomes that program, so
  // look for it instead and say so as soon as it is there.
  // A shell that restarts takes the keycaps down with it, and they need the
  // password to come back, so that is said rather than left to be noticed:
  // a mark is kept while they are on, and found by the shell that starts next.
  readonly property string markCommand: "f=\"${XDG_RUNTIME_DIR:-/tmp}/keycaps.on\"; "

  function run(script) {
    Quickshell.execDetached(["sh", "-c", script])
  }

  Component.onCompleted: root.run(root.markCommand + "[ -e \"$f\" ] && rm -f \"$f\" && omarchy-notification-send '按鍵顯示關掉了' '桌面外殼重啟過。Super + Shift + K 再開一次。'")

  function turnedOn() {
    if (root.active || !reader.running) return
    root.run(root.markCommand + ": > \"$f\"")
    root.active = true
    root.show(["Keys on"])
  }

  Timer {
    interval: 250
    repeat: true
    running: reader.running && !root.active
    onTriggered: if (!readerProbe.running) readerProbe.running = true
  }

  Process {
    id: readerProbe
    command: ["sh", "-c", "pgrep -f -x '(/usr/bin/)?showmethekey-cli' | wc -l"]
    stdout: StdioCollector {
      onStreamFinished: if (root.readerCount(text) > root.readersBefore) root.turnedOn()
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
    // Shows a language badge ("zh" or "en") the same way, beside a Shift cap.
    function language(code: string): string { root.show(["Shift", "lang:" + code]); return "ok" }
  }

  KeycapsWindow { service: root }
  CapsBadge {}
}
