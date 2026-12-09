.pragma library

// A terminal running Claude Code titles itself with a mark and what the
// session is about: a turning half circle or braille spinner while it works,
// and an asterisk once it waits. The mark comes off the label, which shows a
// dot of its own for a session at work.
var busyMark = /^[◐-◓⠀-⣿]\s+/
var idleMark = /^[✳✱✲✴✶✻✽]\s+/

function isBusy(title) {
  return busyMark.test(String(title || ""))
}

function clean(title) {
  var text = String(title || "").replace(busyMark, "").replace(idleMark, "")
  return text.replace(/[\u0000-\u001f\u007f]/g, " ").trim()
}
