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

const plain = () => look({})
// What a link's href holds, with the HTML escaping taken back off.
const hrefs = (html) => (html.match(/href="[^"]*"/g) || []).map((h) => h.slice(6, -1).replace(/&amp;/g, "&"))

test("a code block has a link over it that carries the code to copy", () => {
  const code = "! xdg-open \"$(grep -o 'http://127.0.0.1:4310/?token=[^ ]*' a.log | tail -1)\"\nsecond <line> & more"
  const html = Markdown.toHtml("before\n\n```\n" + code + "\n```\n\nafter", plain())
  const copy = hrefs(html).filter((h) => h.startsWith("copy:"))
  assert.strictEqual(copy.length, 1)
  assert.strictEqual(decodeURIComponent(copy[0].slice(5)), code)
  assert.match(html, />複製<\/a>/)
})

test("the URL inside a code block is not made a link of its own", () => {
  const html = Markdown.toHtml("```\ncurl http://example.com/a\n```", plain())
  assert.deepStrictEqual(hrefs(html).filter((h) => !h.startsWith("copy:")), [])
})

test("a long line of code wraps in place of running off the side", () => {
  const html = Markdown.toHtml("```\nlong\n```", plain())
  assert.match(html, /<pre style="[^"]*white-space:pre-wrap/)
})

test("a bare URL in a line is a link, without the full stop after it", () => {
  const html = Markdown.toHtml("see http://127.0.0.1:4310/?a=1&b=2. Then", plain())
  assert.deepStrictEqual(hrefs(html), ["http://127.0.0.1:4310/?a=1&b=2"])
  assert.match(html, /<\/a>\. Then/)
})

test("a URL ends where Chinese punctuation or a bracket closes it", () => {
  const html = Markdown.toHtml("打開（https://example.com/x）就好，或 https://example.com/y。", plain())
  assert.deepStrictEqual(hrefs(html), ["https://example.com/x", "https://example.com/y"])
})

test("a Markdown link stays one link", () => {
  const html = Markdown.toHtml("[Pixel](https://github.com/a/b) and [https://x.dev](https://x.dev)", plain())
  assert.deepStrictEqual(hrefs(html), ["https://github.com/a/b", "https://x.dev"])
  assert.strictEqual((html.match(/<a /g) || []).length, 2)
})

test("code that is nothing but a URL is a link", () => {
  const html = Markdown.toHtml("open `http://localhost:3000/x` or `npm run dev`", plain())
  assert.deepStrictEqual(hrefs(html), ["http://localhost:3000/x"])
})
