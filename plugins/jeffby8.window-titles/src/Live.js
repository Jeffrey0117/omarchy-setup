.pragma library

// What a session is writing right now. Its record only has an answer once
// the answer is whole, so the words still coming are read off the screen of
// its terminal, as tmux hands it over (helper/sessions live): the last piece
// Claude Code has set down under its "●", when that piece is words and not a
// tool being run.

// How many columns a line takes on a terminal: Chinese, Japanese and Korean
// characters, their punctuation and the full-width forms take two.
function columns(line) {
  var total = 0
  for (var i = 0; i < line.length; i++) {
    var code = line.charCodeAt(i)
    if (code >= 0xd800 && code <= 0xdbff) { total += 2; i++; continue }
    var wide = (code >= 0x1100 && code <= 0x115f) || (code >= 0x2e80 && code <= 0xa4cf) || (code >= 0xac00 && code <= 0xd7a3)
      || (code >= 0xf900 && code <= 0xfaff) || (code >= 0xfe30 && code <= 0xfe4f) || (code >= 0xff00 && code <= 0xff60) || (code >= 0xffe0 && code <= 0xffe6)
    total += wide ? 2 : 1
  }
  return total
}

// A line that says what tools are being run or were: "Running 1 shell
// command…", "Read 3 files, ran 3 shell commands".
function toolNote(line) {
  return /^[A-Z][a-z]+ \d+ [a-z][a-z ,\d]*…?$/.test(String(line).trim())
}

// The words being written, from a screen `width` columns wide. Empty when
// the last thing on it is a tool, or belongs to a turn already answered.
function writing(screen, width) {
  var lines = String(screen || "").split("\n")
  var start = -1
  for (var i = lines.length - 1; i >= 0; i--) {
    if (lines[i].indexOf("● ") === 0) { start = i; break }
  }
  if (start < 0) return ""
  // A tool is named with what it is given in brackets.
  if (/^● [A-Za-z_][\w:.-]*\(/.test(lines[start]) || toolNote(lines[start].slice(2))) return ""
  var block = [lines[start].slice(2)]
  var end = start + 1
  for (; end < lines.length; end++) {
    var line = lines[end]
    if (line !== "" && line.indexOf("  ") !== 0) break
    // What a tool gave back hangs under it from this mark.
    if (/^\s+⎿/.test(line)) return ""
    // Tools run after it are noted under it: its words end there.
    if (toolNote(line)) break
    block.push(line)
  }
  // Something asked after it: it is the answer of a turn gone by. The line
  // to type in is the one under a rule, and is not something asked.
  for (var after = end; after < lines.length; after++) {
    if (lines[after].indexOf("❯") === 0 && lines[after - 1].indexOf("─") !== 0) return ""
  }
  while (block.length && block[block.length - 1].trim() === "") block.pop()
  // Words said between tools are cut down to a line by the terminal, marked
  // so, once they are whole: not what was written, which is on record.
  if (block.length && /· summary\s*$/.test(block[block.length - 1])) return ""
  // The terminal broke the lines to fit its width, which is not this pane's:
  // a line the next line's first word would not have fitted on is put back
  // together with it. Lines after the first carry two columns of margin.
  var joined = []
  for (var n = 0; n < block.length; n++) {
    var piece = n === 0 ? block[n] : block[n].slice(2)
    var before = n > 0 ? block[n - 1] : ""
    var word = block[n].trim().split(" ")[0]
    var broken = n > 0 && joined.length && before.trim() !== "" && block[n].trim() !== ""
      && !/^\s*([-*+] |\d+[.)] |[|─-╿>#])/.test(piece)
      && width > 0 && columns(before) + (n === 1 ? 2 : 0) + 1 + columns(word) > width
    if (broken) joined[joined.length - 1] += (columns(before) + (n === 1 ? 2 : 0) >= width ? "" : " ") + piece.trim()
    else joined.push(piece)
  }
  return joined.join("\n")
}

// The letters of a text, without what a terminal and a record set differently:
// space, punctuation, the marks of Markdown and the lines of a drawn table.
function letters(text) {
  return String(text || "").replace(/[\s\x00-\x2f\x3a-\x40\x5b-\x60\x7b-\x7f•─-╿]/g, "")
}

// Whether what was read off the screen is the answer now on record: then
// there is nothing more to show than the answer itself.
function same(live, reply) {
  var seen = letters(live)
  if (seen === "") return true
  return letters(reply).indexOf(seen.slice(0, 24)) === 0
}

// An answer in its three pieces (lead, body, asks), only its first `count`
// characters: how it is typed out as it comes in. Below zero, all of it.
function typed(pieces, count) {
  if (count < 0) return pieces
  var lead = String(pieces.lead || ""), body = String(pieces.body || ""), asks = String(pieces.asks || "")
  return {
    lead: lead.slice(0, count),
    body: body.slice(0, Math.max(0, count - lead.length)),
    asks: asks.slice(0, Math.max(0, count - lead.length - body.length))
  }
}
