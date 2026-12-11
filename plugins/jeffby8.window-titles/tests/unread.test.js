// Run: node --test plugins/jeffby8.window-titles/tests/
// Unread.js is a QML library (.pragma library), so it is loaded as text.
const test = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")

const source = fs.readFileSync(path.join(__dirname, "../src/Unread.js"), "utf8").replace(/^\.pragma library$/m, "")
const Unread = new Function(source + "\nreturn { keyOf: keyOf, step: step, prune: prune, without: without, atOf: atOf }")()

const win = (more) => Object.assign({ address: "aa11", id: "", busy: false, focused: false }, more)

test("a turn that ends is unread, however short, when nobody is said to be looking", () => {
  let state = Unread.step({}, {}, [win({ busy: true, focused: true })], 1000)
  assert.deepStrictEqual(state.unread, {})
  state = Unread.step(state.working, state.unread, [win({ focused: true })], 1500)
  assert.deepStrictEqual(state.unread, { aa11: 1500 })
  assert.strictEqual(state.came.length, 1)
  assert.strictEqual(state.came[0].worked, 500)
})

test("it stays unread while the window is focused, looked at or left alone", () => {
  let unread = { aa11: 1500 }
  for (let now = 2000; now < 6000; now += 1000) {
    unread = Unread.step({}, unread, [win({ focused: now % 2000 === 0 })], now).unread
  }
  assert.deepStrictEqual(unread, { aa11: 1500 })
})

test("saying the next thing to it reads it: at work again, no longer unread", () => {
  const state = Unread.step({}, { aa11: 1500 }, [win({ busy: true })], 3000)
  assert.deepStrictEqual(state.unread, {})
  assert.deepStrictEqual(state.working, { aa11: 3000 })
})

test("a session with no window is unread like any other, by its id", () => {
  const kept = { address: "", id: "sess-1", busy: true }
  let state = Unread.step({}, {}, [kept], 1000)
  state = Unread.step(state.working, state.unread, [Object.assign({}, kept, { busy: false })], 9000)
  assert.deepStrictEqual(state.unread, { "sess-1": 9000 })
})

test("kept by window until the session is known, then by session", () => {
  let state = Unread.step({}, {}, [win({ busy: true })], 1000)
  state = Unread.step(state.working, state.unread, [win({ busy: true, id: "sess-1" })], 2000)
  assert.deepStrictEqual(state.working, { "sess-1": 1000 })
  state = Unread.step({}, { aa11: 1500 }, [win({ id: "sess-1" })], 3000)
  assert.deepStrictEqual(state.unread, { "sess-1": 1500 })
})

test("marked read by hand, whichever way it was kept", () => {
  assert.deepStrictEqual(Unread.without({ "sess-1": 5, bb22: 6 }, { id: "sess-1", address: "aa11" }), { bb22: 6 })
  assert.deepStrictEqual(Unread.without({ aa11: 5 }, { id: "sess-1", address: "aa11" }), {})
  assert.strictEqual(Unread.atOf({ "sess-1": 5 }, "sess-1", "aa11"), 5)
  assert.strictEqual(Unread.atOf({ aa11: 7 }, "", "aa11"), 7)
  assert.strictEqual(Unread.atOf({}, "sess-1", "aa11"), 0)
})

test("a session that is gone leaves nothing behind", () => {
  assert.deepStrictEqual(Unread.prune({ "sess-1": 5, "sess-2": 6, aa11: 7 }, [{ id: "sess-1", address: "" }, { id: "", address: "aa11" }]), { "sess-1": 5, aa11: 7 })
})

// Looked at: the window in use, or the session chosen in the list, at the
// moment the turn ends. Main.qml says which; here it is whatever is passed.
const focusedOnes = (one) => !!one.focused

test("a turn that ends while it is being looked at is read already", () => {
  let state = Unread.step({}, {}, [win({ busy: true, focused: true })], 1000, focusedOnes)
  state = Unread.step(state.working, state.unread, [win({ focused: true })], 1500, focusedOnes)
  assert.deepStrictEqual(state.unread, {})
  assert.strictEqual(state.came.length, 1)
})

test("one that ends while something else is looked at is unread", () => {
  let state = Unread.step({}, {}, [win({ busy: true })], 1000, focusedOnes)
  state = Unread.step(state.working, state.unread, [win()], 1500, focusedOnes)
  assert.deepStrictEqual(state.unread, { aa11: 1500 })
})

test("looking at it later does not read it: only the moment it ends counts", () => {
  let unread = { aa11: 1500 }
  for (let now = 2000; now < 5000; now += 1000) unread = Unread.step({}, unread, [win({ focused: true })], now, focusedOnes).unread
  assert.deepStrictEqual(unread, { aa11: 1500 })
})
