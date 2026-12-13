// Run: node --test plugins/jeffby8.window-titles/tests/
// Live.js is a QML library (.pragma library), so it is loaded as text.
const test = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")

const source = fs.readFileSync(path.join(__dirname, "../src/Live.js"), "utf8").replace(/^\.pragma library$/m, "")
const Live = new Function(source + "\nreturn { columns: columns, writing: writing, same: same, typed: typed }")()

const RULE = "─".repeat(60)
const foot = ["", "✻ Shenaniganing… (1m 10s · ↓ 5.6k tokens)", "", RULE, "❯ ", RULE, "  ⏵⏵ auto mode on"]
const screen = (lines) => lines.concat(foot).join("\n")

test("the words under the last mark are what is being written", () => {
  const text = Live.writing(screen(["❯ 好喔", "", "● 第一句。", "", "  第二段在這裡", "  - 一點"]), 60)
  assert.strictEqual(text, "第一句。\n\n第二段在這裡\n- 一點")
})

test("a tool being run is not words", () => {
  assert.strictEqual(Live.writing(screen(["● 先說一句。", "", "● Bash(ls -la)", "  ⎿  Running…"]), 60), "")
  assert.strictEqual(Live.writing(screen(["● Time the list read", "  ⎿  $ cd somewhere"]), 60), "")
  assert.strictEqual(Live.writing(screen(["● Skill(omarchy-make-plugin)"]), 60), "")
})

test("a note of the tools being run is not words, nor part of the words above it", () => {
  assert.strictEqual(Live.writing(screen(["● 先說一句。", "", "● Running 1 shell command…"]), 60), "")
  assert.strictEqual(Live.writing(screen(["● Read 3 files, ran 3 shell commands"]), 60), "")
  assert.strictEqual(Live.writing(screen(["● 正在寫的一句", "", "  Running 1 shell command…"]), 60), "正在寫的一句")
})

test("words the terminal has cut down to a summary are not what was written", () => {
  const lines = ["  Ran 3 shell commands", "", "● 第一次量測發現一個要修的問題：畫面上的", "  狀態列被誤當成回覆內容。 · summary", "", "  Running 1 shell command…"]
  assert.strictEqual(Live.writing(screen(lines), 60), "")
})

test("an answer with something asked after it belongs to a turn gone by", () => {
  const lines = ["● 上一輪的回答。", "", "✻ Brewed for 42s", "", "❯ 新的問題"]
  assert.strictEqual(Live.writing(screen(lines), 60), "")
})

test("the line to type in is not something asked", () => {
  assert.strictEqual(Live.writing(screen(["● 還在寫"]), 60), "還在寫")
})

test("nothing on the screen, nothing written", () => {
  assert.strictEqual(Live.writing("", 60), "")
  assert.strictEqual(Live.writing(screen(["❯ 好喔"]), 60), "")
})

test("lines the terminal broke to fit are put back together", () => {
  // 40 columns: the next word would not have fitted on the first line.
  const lines = ["● one two three four five six seven", "  eightnineten eleven", "", "  short line", "  another"]
  assert.strictEqual(Live.writing(screen(lines), 40), "one two three four five six seven eightnineten eleven\n\nshort line\nanother")
})

test("Chinese counts two columns a character when lines are put back", () => {
  // "● " + 16 characters = 34 columns; the next run of 6 (12 columns) would pass 40.
  const lines = ["● 一二三四五六七八九十一二三四五 tmux", "  裡的對話可以", "  下一行"]
  assert.strictEqual(Live.columns("一二 ab"), 7)
  assert.strictEqual(Live.writing(screen(lines), 40), "一二三四五六七八九十一二三四五 tmux 裡的對話可以\n下一行")
})

test("a list item is never joined to the line before it", () => {
  const lines = ["● one two three four five six seven ei", "  - item that is long enough to wrap"]
  assert.strictEqual(Live.writing(screen(lines), 40), "one two three four five six seven ei\n- item that is long enough to wrap")
})

test("what is on the screen is the answer on record, however each is set", () => {
  assert.strictEqual(Live.same("可以做到，但只有 ct 開的對話能真的一個字一個字跟著終端機長出來", "**可以做到**，但只有 `ct` 開的對話能真的一個字一個字跟著終端機長出來；一般的不行。"), true)
  assert.strictEqual(Live.same("還在摸清楚面板現在怎麼讀回覆", "可以做到，但只有 ct 開的對話"), false)
  assert.strictEqual(Live.same("", "anything"), true)
  assert.strictEqual(Live.same("新的一段", ""), false)
})

test("an answer is typed out lead first, then body, then what it asks", () => {
  const pieces = { lead: "abc", body: "defgh", asks: "ij?" }
  assert.deepStrictEqual(Live.typed(pieces, 2), { lead: "ab", body: "", asks: "" })
  assert.deepStrictEqual(Live.typed(pieces, 5), { lead: "abc", body: "de", asks: "" })
  assert.deepStrictEqual(Live.typed(pieces, 9), { lead: "abc", body: "defgh", asks: "i" })
  assert.strictEqual(Live.typed(pieces, -1), pieces)
})
