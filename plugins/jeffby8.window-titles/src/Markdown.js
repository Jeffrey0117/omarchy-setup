.pragma library

// What a session answers, from Markdown to the rich text a Text draws, so
// that it can be coloured as the terminal colours it: code in one colour,
// bold standing out from the words around it, headings in the session's own.
// Qt's own Markdown gives no say over any of that.
//
// Only what an answer is made of: paragraphs, headings, lists, tables, code,
// quotes, rules; bold, italics, code and links within a line.
//
//   toHtml(text, { text, strong, code, heading, faint, mono })   colours as "#rrggbb"
//
// Two kinds of link come out of it, for whatever shows the text to act on:
// an address (http or https), written as a Markdown link, bare in a line, or
// alone in code, to be opened; and over every code block one whose href is
// "copy:" and then the block's code (as encodeURIComponent leaves it), to be
// copied.

function escape(text) {
  return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function anchor(target, label, look) {
  return "<a href=\"" + target.replace(/"/g, "%22") + "\" style=\"color:" + (look.link || look.code) + ";\">" + label + "</a>"
}

// A bare address ends at a space, a quote, or Chinese punctuation; a full
// stop, comma or closing bracket at its end belongs to the sentence. The
// line is escaped already, so an angle bracket after it shows as an entity.
var ADDRESS = /https?:\/\/[^\s"'`\u0001\u3000-\u303f\uff00-\uffef]+/g
function addresses(text, look, hold) {
  return text.replace(ADDRESS, function(found) {
    var url = found.split(/&(?:lt|gt);/)[0]
    var end = url.match(/[.,;:!?\]})]+$/)
    if (end) {
      var cut = end[0]
      // A bracket closing one opened inside the address is part of it.
      if (cut[0] === ")" && url.indexOf("(") !== -1) cut = cut.slice(1)
      url = url.slice(0, url.length - cut.length)
    }
    if (!/^https?:\/\/./.test(url)) return found
    return hold(anchor(url, url, look)) + found.slice(url.length)
  })
}

// Within a line. Code is taken out first, so nothing inside it is read as
// anything else, and put back at the end.
function inline(text, look) {
  var held = []
  function hold(html) { held.push(html); return "\u0001" + (held.length - 1) + "\u0001" }
  var out = String(text).replace(/`([^`\n]+)`/g, function(all, code) {
    var span = "<span style=\"font-family:'" + look.mono + "'; color:" + look.code + ";\">" + escape(code) + "</span>"
    return hold(/^https?:\/\/[^\s"]+$/.test(code) ? anchor(escape(code), span, look) : span)
  })
  out = escape(out)
  // Links are taken out as code is, so an address in one is not linked twice.
  out = out.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, function(all, label, target) {
    return hold(anchor(target, label, look))
  })
  out = addresses(out, look, hold)
  out = out.replace(/\*\*([^*\n]+?)\*\*/g, "<b style=\"color:" + look.strong + ";\">$1</b>")
  out = out.replace(/(^|[^*\w])\*([^*\s][^*\n]*?)\*(?![*\w])/g, "$1<i>$2</i>")
  out = out.replace(/\u0001(\d+)\u0001/g, function(all, index) { return held[Number(index)] })
  return out
}

function cells(line) {
  var row = line.trim().replace(/^\|/, "").replace(/\|$/, "")
  // A bar inside code is not a column's edge.
  var parts = []
  var now = ""
  var inCode = false
  for (var i = 0; i < row.length; i++) {
    var c = row[i]
    if (c === "`") inCode = !inCode
    if (c === "\\" && row[i + 1] === "|") { now += "|"; i++; continue }
    if (c === "|" && !inCode) { parts.push(now.trim()); now = ""; continue }
    now += c
  }
  parts.push(now.trim())
  return parts
}

function toHtml(text, look) {
  var lines = String(text || "").replace(/\r/g, "").split("\n")
  var out = []
  // Lines set apart by this much, where what shows them cannot itself.
  var leading = look.leading ? "line-height:" + look.leading + "%;" : ""
  var lead = leading ? " style=\"" + leading + "\"" : ""
  // How far apart the blocks stand, in pixels: none over each and this much
  // under it, in place of the margins Qt gives, which are for a page and
  // leave an answer that would fit in view running off it.
  var gap = look.gap > 0 ? Math.round(look.gap) : 0
  function apart(over, under) { return gap ? "margin-top:" + over + "px; margin-bottom:" + under + "px;" : "" }
  function styled(style) { return style ? " style=\"" + style + "\"" : "" }
  var block = styled((apart(0, gap) + " " + leading).trim())
  var paragraph = []
  // The lists open, innermost last: { tag, indent }.
  var lists = []
  // A list inside another has nothing under it: the outer one has.
  function listOpen(tag) { return "<" + tag + styled(lists.length > 1 ? apart(0, 0) : apart(0, gap)) + ">" }

  function endParagraph() {
    if (!paragraph.length) return
    out.push("<p" + block + ">" + paragraph.map(function(line) { return inline(line, look) }).join("<br>") + "</p>")
    paragraph = []
  }
  function endLists(to) {
    while (lists.length > (to || 0)) out.push("</li></" + lists.pop().tag + ">")
  }
  function endAll() { endParagraph(); endLists(0) }

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]

    var fence = line.match(/^\s*(```|~~~)/)
    if (fence) {
      endAll()
      var code = []
      for (i++; i < lines.length && !new RegExp("^\\s*" + fence[1]).test(lines[i]); i++) code.push(lines[i])
      var copy = "<a href=\"copy:" + encodeURIComponent(code.join("\n")) + "\" style=\"color:" + (look.link || look.code) + "; text-decoration:none;\">" + (look.copy || "複製") + "</a>"
      out.push("<table width=\"100%\" cellpadding=\"8\" cellspacing=\"0\">"
        + "<tr><td bgcolor=\"" + look.faint + "\" align=\"right\">" + copy + "</td></tr>"
        + "<tr><td bgcolor=\"" + look.faint + "\">"
        + "<pre style=\"font-family:'" + look.mono + "'; color:" + look.code + "; white-space:pre-wrap;\">" + escape(code.join("\n")) + "</pre></td></tr></table>")
      continue
    }

    if (/^\s*$/.test(line)) { endParagraph(); continue }

    var heading = line.match(/^(#{1,6})\s+(.*?)\s*#*$/)
    if (heading) {
      endAll()
      var level = Math.min(heading[1].length + 2, 5)
      out.push("<h" + level + " style=\"color:" + look.heading + ";" + (gap ? " " + apart(gap, Math.round(gap / 2)) : "") + "\">" + inline(heading[2], look) + "</h" + level + ">")
      continue
    }

    if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(line)) { endAll(); out.push("<hr>"); continue }

    if (/^\s*\|/.test(line) && i + 1 < lines.length && /^\s*\|?\s*:?-{2,}/.test(lines[i + 1])) {
      endAll()
      var table = "<table border=\"1\" cellpadding=\"6\" cellspacing=\"0\" style=\"border-color:" + look.faint + ";\"><tr>"
      cells(line).forEach(function(cell) { table += "<th style=\"color:" + look.strong + ";\" align=\"left\">" + inline(cell, look) + "</th>" })
      table += "</tr>"
      for (i += 2; i < lines.length && /^\s*\|/.test(lines[i]); i++) {
        table += "<tr>"
        cells(lines[i]).forEach(function(cell) { table += "<td>" + inline(cell, look) + "</td>" })
        table += "</tr>"
      }
      i--
      out.push(table + "</table>")
      continue
    }

    var item = line.match(/^(\s*)([-*+]|\d+[.)])\s+(.*)$/)
    if (item) {
      endParagraph()
      var indent = item[1].length
      var tag = /\d/.test(item[2]) ? "ol" : "ul"
      while (lists.length && indent < lists[lists.length - 1].indent) out.push("</li></" + lists.pop().tag + ">")
      if (lists.length && indent === lists[lists.length - 1].indent && tag !== lists[lists.length - 1].tag) {
        out.push("</li></" + lists.pop().tag + ">")
      }
      if (lists.length && indent === lists[lists.length - 1].indent) {
        out.push("</li><li" + lead + ">")
      } else {
        lists.push({ tag: tag, indent: indent })
        out.push(listOpen(tag) + "<li" + lead + ">")
      }
      out.push(inline(item[3], look))
      continue
    }

    var quote = line.match(/^\s*>\s?(.*)$/)
    if (quote) {
      endAll()
      out.push("<blockquote><i>" + inline(quote[1], look) + "</i></blockquote>")
      continue
    }

    // More of a list item, set under it.
    if (lists.length && /^\s+\S/.test(line) && !paragraph.length) {
      out.push("<br>" + inline(line.trim(), look))
      continue
    }

    endLists(0)
    paragraph.push(line.trim())
  }
  endAll()
  return "<div style=\"color:" + look.text + ";\">" + out.join("\n") + "</div>"
}
