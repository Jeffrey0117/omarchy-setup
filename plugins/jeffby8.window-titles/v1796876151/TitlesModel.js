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

function isIdle(title) {
  return idleMark.test(String(title || ""))
}

function clean(title) {
  var text = String(title || "").replace(busyMark, "").replace(idleMark, "")
  // A site's count of what is unread, which a browser puts ahead of the page's
  // title: "(2) ".
  text = text.replace(/^\(\d+\+?\)\s+/, "")
  return text.replace(/[\u0000-\u001f\u007f]/g, " ").trim()
}

// Hyprland's lists arrive as Qt lists: counted, not Array.isArray.
function hasTag(tags, name) {
  if (!tags || !(tags.length > 0)) return false
  for (var i = 0; i < tags.length; i++) {
    if (String(tags[i]) === name || String(tags[i]) === name + "*") return true
  }
  return false
}
