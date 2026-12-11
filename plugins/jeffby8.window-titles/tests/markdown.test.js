// Run: node --test plugins/jeffby8.window-titles/tests/
// Markdown.js is a QML library (.pragma library), so it is loaded as text.
const test = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")

const source = fs.readFileSync(path.join(__dirname, "../src/Markdown.js"), "utf8").replace(/^\.pragma library$/m, "")
const Markdown = new Function(source + "\nreturn { toHtml: toHtml }")()

const look = (more) => Object.assign({ text: "#aaaaaa", strong: "#ffffff", code: "#00ff00", heading: "#ff0000", faint: "#222222", mono: "Mono" }, more)

test("with a gap, a paragraph has no room over it and the gap under it", () => {
  const html = Markdown.toHtml("one\n\ntwo", look({ gap: 7, leading: 135 }))
  const paragraphs = html.match(/<p[^>]*>/g)
  assert.strictEqual(paragraphs.length, 2)
  for (const p of paragraphs) {
    assert.match(p, /margin-top:0px/)
    assert.match(p, /margin-bottom:7px/)
    assert.match(p, /line-height:135%/)
  }
})

test("with a gap, a list has the gap under it and a list inside it none", () => {
  const html = Markdown.toHtml("- a\n  - b\n- c", look({ gap: 7 }))
  const lists = html.match(/<ul[^>]*>/g)
  assert.strictEqual(lists.length, 2)
  assert.match(lists[0], /margin-top:0px; margin-bottom:7px/)
  assert.match(lists[1], /margin-top:0px; margin-bottom:0px/)
})

test("with a gap, a heading stands nearer to what it heads than to what came before", () => {
  const html = Markdown.toHtml("before\n\n## Title\n\nafter", look({ gap: 8 }))
  const heading = html.match(/<h4[^>]*>/)[0]
  assert.match(heading, /margin-top:8px/)
  assert.match(heading, /margin-bottom:4px/)
})

test("without a gap, blocks are left with the margins Qt gives them", () => {
  const html = Markdown.toHtml("one\n\n- a\n\n## T", look({}))
  assert.doesNotMatch(html, /margin-/)
})
