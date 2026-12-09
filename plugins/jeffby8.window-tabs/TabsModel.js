.pragma library

// A terminal running Claude Code titles itself with a mark and what the
// session is about: a turning half circle or braille spinner while it works,
// and an asterisk once it waits. The mark comes off the tab, which shows a
// dot of its own for a session at work.
var busyMark = /^[◐-◓⠀-⣿]\s+/
var idleMark = /^[✳✱✲✴✶✻✽]\s+/

function isBusy(title) {
  return busyMark.test(String(title || ""))
}

function clean(title) {
  var text = String(title || "").replace(busyMark, "").replace(idleMark, "")
  // A title comes from whatever the window runs, and the bar's label may read
  // markup: keep it from being any.
  return text.replace(/[\u0000-\u001f\u007f]/g, " ").replace(/</g, "‹").replace(/>/g, "›").replace(/&/g, "＆").trim()
}

// A wide character, such as a Chinese one, takes the room of two letters.
function widthOf(character) {
  var code = character.codePointAt(0)
  var wide = (code >= 0x1100 && code <= 0x115f) || (code >= 0x2e80 && code <= 0xa4cf)
    || (code >= 0xac00 && code <= 0xd7a3) || (code >= 0xf900 && code <= 0xfaff)
    || (code >= 0xfe30 && code <= 0xfe4f) || (code >= 0xff00 && code <= 0xff60)
    || (code >= 0xffe0 && code <= 0xffe6) || (code >= 0x1f300 && code <= 0x1faff)
    || (code >= 0x20000 && code <= 0x3fffd)
  return wide ? 2 : 1
}

// The text cut to fit `room` letters, ending in an ellipsis when cut.
function fit(text, room) {
  var characters = Array.from(String(text || ""))
  var used = 0
  for (var i = 0; i < characters.length; i++) used += widthOf(characters[i])
  if (used <= room) return characters.join("")
  var kept = []
  var width = 1
  for (var j = 0; j < characters.length; j++) {
    var next = widthOf(characters[j])
    if (width + next > room) break
    kept.push(characters[j])
    width += next
  }
  return kept.join("").replace(/\s+$/, "") + "…"
}

// How many letters each of `count` tabs gets out of a shared budget.
function roomFor(count, budget) {
  if (count <= 0) return 0
  return Math.max(6, Math.min(22, Math.floor(budget / count)))
}

// Left to right, then top to bottom, as the windows lie on the screen.
function byPlace(left, right) {
  if (left.x !== right.x) return left.x - right.x
  if (left.y !== right.y) return left.y - right.y
  return left.address < right.address ? -1 : left.address > right.address ? 1 : 0
}
