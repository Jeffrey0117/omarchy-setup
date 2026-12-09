.pragma library

// Turns the key names showmethekey-cli reports (KEY_A, KEY_LEFTCTRL) into
// what is printed on a keycap.

var modifierOf = {
  KEY_LEFTCTRL: "ctrl", KEY_RIGHTCTRL: "ctrl",
  KEY_LEFTALT: "alt", KEY_RIGHTALT: "alt",
  KEY_LEFTSHIFT: "shift", KEY_RIGHTSHIFT: "shift",
  KEY_LEFTMETA: "super", KEY_RIGHTMETA: "super"
}

var modifierOrder = ["ctrl", "alt", "shift", "super"]
var modifierLabel = { ctrl: "Ctrl", alt: "Alt", shift: "Shift", super: "Super" }

// Keys that type a character: plain, then with Shift.
var typed = {
  KEY_1: "1!", KEY_2: "2@", KEY_3: "3#", KEY_4: "4$", KEY_5: "5%",
  KEY_6: "6^", KEY_7: "7&", KEY_8: "8*", KEY_9: "9(", KEY_0: "0)",
  KEY_MINUS: "-_", KEY_EQUAL: "=+", KEY_LEFTBRACE: "[{", KEY_RIGHTBRACE: "]}",
  KEY_SEMICOLON: ";:", KEY_APOSTROPHE: "'\"", KEY_GRAVE: "`~", KEY_BACKSLASH: "\\|",
  KEY_COMMA: ",<", KEY_DOT: ".>", KEY_SLASH: "/?"
}

var named = {
  KEY_ENTER: "↵", KEY_KPENTER: "↵", KEY_BACKSPACE: "⌫", KEY_SPACE: "Space",
  KEY_TAB: "Tab", KEY_ESC: "Esc", KEY_CAPSLOCK: "Caps", KEY_DELETE: "Del", KEY_INSERT: "Ins",
  KEY_HOME: "Home", KEY_END: "End", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn",
  KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
  KEY_SYSRQ: "PrtSc", KEY_PRINT: "PrtSc", KEY_COMPOSE: "Menu", KEY_MENU: "Menu",
  KEY_VOLUMEUP: "Vol+", KEY_VOLUMEDOWN: "Vol-", KEY_MUTE: "Mute",
  KEY_BRIGHTNESSUP: "Bright+", KEY_BRIGHTNESSDOWN: "Bright-"
}

function modifier(keyName) {
  return modifierOf[keyName] || ""
}

// What the key's cap says, and whether Shift changes what it types.
function cap(keyName, shifted) {
  var name = String(keyName || "")
  var letter = /^KEY_([A-Z])$/.exec(name)
  if (letter) return { text: letter[1], shifts: true }
  if (typed[name]) return { text: typed[name].charAt(shifted ? 1 : 0), shifts: true }
  if (named[name]) return { text: named[name], shifts: false }
  var fn = /^KEY_(F\d{1,2})$/.exec(name)
  if (fn) return { text: fn[1], shifts: false }
  var keypad = /^KEY_KP(\d)$/.exec(name)
  if (keypad) return { text: keypad[1], shifts: false }
  // Anything else by its own name: KEY_SCROLLLOCK reads Scrolllock.
  var rest = name.replace(/^(KEY|BTN)_/, "").toLowerCase()
  if (!/^[a-z0-9_]{1,24}$/.test(rest)) return { text: "?", shifts: false }
  return { text: rest.charAt(0).toUpperCase() + rest.slice(1).replace(/_/g, " "), shifts: false }
}

// Keys of ordinary typing and moving about in text, which go unshown unless
// Ctrl, Alt or Super makes a shortcut of them: only the keys that are easy to
// press without meaning to, or to be unsure of, are worth a cap.
var typing = {
  KEY_ENTER: true, KEY_KPENTER: true, KEY_BACKSPACE: true, KEY_SPACE: true, KEY_TAB: true,
  KEY_UP: true, KEY_DOWN: true, KEY_LEFT: true, KEY_RIGHT: true
}

function isOrdinary(keyName) {
  var name = String(keyName || "")
  return /^KEY_[A-Z]$/.test(name) || /^KEY_KP/.test(name) || !!typed[name] || !!typing[name]
}

// Whether a key pressed while these modifiers are held is worth showing.
function worthShowing(holding, keyName) {
  if (!isOrdinary(keyName)) return true
  var makers = ["ctrl", "alt", "super"]
  for (var i = 0; i < makers.length; i++) {
    var holders = holding ? holding[makers[i]] : null
    if (holders && Object.keys(holders).length > 0) return true
  }
  return false
}

// A modifier's cap says which side it is on, "L Shift" or "R Shift", so the
// one pressed can be told; the Super key has no side worth telling.
function sideOf(keyName) {
  var name = String(keyName || "")
  if (name.indexOf("KEY_LEFT") === 0) return "L"
  if (name.indexOf("KEY_RIGHT") === 0) return "R"
  return ""
}

function label(keyName) {
  var name = modifierOf[keyName]
  if (!name) return ""
  var side = name === "super" ? "" : sideOf(keyName)
  return (side ? side + " " : "") + modifierLabel[name]
}

// The cap for a modifier held by these keys: sided when one side holds it,
// plain when both do.
function heldLabel(name, holders) {
  var keys = Object.keys(holders || {})
  if (keys.length === 1) return label(keys[0])
  return modifierLabel[name]
}

// The caps to show for a key pressed while modifiers are held, `holding`
// giving for each modifier the keys that hold it: Ctrl, then Alt, Shift and
// Super, then the key. Shift alone with a key it changes is not a cap of its
// own: the key shows what it types, "!" for Shift + 1.
function chord(holding, keyName) {
  var mods = []
  for (var i = 0; i < modifierOrder.length; i++) {
    var holders = holding ? holding[modifierOrder[i]] : null
    if (holders && Object.keys(holders).length > 0) mods.push(modifierOrder[i])
  }
  var onlyShift = mods.length === 1 && mods[0] === "shift"
  var plain = cap(keyName, false)
  if (onlyShift && plain.shifts) return [cap(keyName, true).text]
  var caps = []
  for (var j = 0; j < mods.length; j++) caps.push(heldLabel(mods[j], holding[mods[j]]))
  caps.push(plain.text)
  return caps
}

// One line from showmethekey-cli: a key going down or up, or null for
// anything else it prints.
function parse(line) {
  var event
  try { event = JSON.parse(String(line || "")) } catch (error) { return null }
  if (!event || event.event_name !== "KEYBOARD_KEY") return null
  var name = String(event.key_name || "")
  if (!/^[A-Z0-9_]{1,40}$/.test(name)) return null
  var state = String(event.state_name || "")
  if (state !== "PRESSED" && state !== "RELEASED") return null
  return { key: name, pressed: state === "PRESSED" }
}
