// The dictionary as an app of its own: the word large, how it is said, and
// one tab for each sense, moved between from the keyboard.
CC.mount = (entry, suggestions) => {
  const app = CC.el("div")
  app.id = CC.APP_ID
  const search = CC.searchBox(entry ? entry.word : "")
  const head = CC.el("div", entry ? "cc-head" : "cc-head cc-big")
  head.append(search.wrap)
  app.append(head)

  // Every meaning of the word, whatever sense or part of speech it is under,
  // as one flat list: each is a cell of the grid.
  const meanings = entry ? entry.tabs.flatMap((tab) => tab.definitions.map((definition) => ({ pos: tab.pos, guide: tab.guide, definition }))) : []
  let active = 0
  let cells = []
  const body = CC.el("div", "cc-body")

  const play = (region) => {
    if (!entry) return
    const pron = entry.prons.find((known) => known.region === region && known.audio) || entry.prons.find((known) => known.audio)
    if (pron) new Audio(pron.audio).play().catch(() => {})
  }

  const posShort = { verb: "v", noun: "n", adjective: "adj", adverb: "adv", preposition: "prep", conjunction: "conj", pronoun: "pron", exclamation: "excl", determiner: "det", "phrasal verb": "phr v", idiom: "idiom" }
  const posClass = (pos) => "cc-pos-" + (["adverb", "verb", "noun", "adjective"].find((known) => pos.indexOf(known) !== -1) || "other")

  // What a meaning is in full: shown under the grid for the cell the pointer
  // or the arrow keys are on.
  const drawDetail = (meaning) => {
    const definition = meaning.definition
    const card = CC.el("div", "cc-def")
    if (definition.phrase) card.append(CC.el("div", "cc-phrase", definition.phrase))
    const line = CC.el("div", "cc-meaning")
    if (meaning.pos) line.append(CC.el("span", "cc-t-pos " + posClass(meaning.pos), meaning.pos))
    if (definition.level) line.append(CC.el("span", "cc-level", definition.level))
    if (definition.grammar) line.append(CC.el("span", "cc-gram", definition.grammar))
    line.append(CC.el("span", "", definition.meaning))
    card.append(line)
    // The examples side by side, ruled as the grid of meanings is, so more of
    // them are read at once than a list down the page would show.
    if (definition.examples.length > 0) {
      const examples = CC.el("div", "cc-examples")
      for (const example of definition.examples) {
        const cell = CC.el("div", "cc-example")
        cell.append(CC.el("div", "", example.text))
        if (example.translation) cell.append(CC.el("div", "cc-example-zh", example.translation))
        examples.append(cell)
      }
      card.append(examples)
    }
    return card
  }

  const show = (index) => {
    if (meanings.length === 0) return
    active = (index + meanings.length) % meanings.length
    cells.forEach((cell, at) => cell.classList.toggle("cc-active", at === active))
    cells[active].scrollIntoView({ block: "nearest" })
    body.replaceChildren(drawDetail(meanings[active]))
    body.scrollTop = 0
  }

  // The grid: nothing but meanings, as many to a row as fit, each with its
  // part of speech as a small coloured mark.
  const drawGrid = () => {
    const grid = CC.el("div", "cc-grid")
    cells = meanings.map((meaning, index) => {
      const cell = CC.el("button", "cc-cell")
      if (meaning.pos) cell.append(CC.el("span", "cc-t-pos " + posClass(meaning.pos), "(" + (posShort[meaning.pos] || meaning.pos) + ")"))
      cell.append(CC.el("span", "", meaning.definition.translation || meaning.definition.meaning))
      cell.addEventListener("mouseenter", () => show(index))
      cell.addEventListener("click", () => show(index))
      return cell
    })
    grid.append(...cells)
    return grid
  }

  // The grid is to be seen whole: its type starts small and goes smaller,
  // with narrower cells, until every meaning fits without scrolling.
  const fitGrid = (grid) => {
    for (const size of [15, 14, 13, 12, 11, 10]) {
      grid.style.setProperty("--cc-cell", size + "px")
      if (grid.scrollHeight <= grid.clientHeight + 1) return
    }
  }

  // How many cells the grid puts in a row, for the up and down arrows.
  const perRow = () => {
    if (cells.length === 0) return 1
    const top = cells[0].offsetTop
    const next = cells.findIndex((cell) => cell.offsetTop !== top)
    return next === -1 ? cells.length : next
  }

  if (entry) {
    const title = CC.el("div", "cc-title")
    title.append(CC.el("h1", "cc-word", entry.word))
    for (const pron of entry.prons) {
      const button = CC.el("button", "cc-pron", pron.region + (pron.ipa ? "  /" + pron.ipa + "/" : "") + (pron.audio ? "  ▶" : ""))
      button.addEventListener("click", () => play(pron.region))
      title.append(button)
    }
    const grid = drawGrid()
    addEventListener("resize", () => fitGrid(grid))
    requestAnimationFrame(() => fitGrid(grid))
    app.append(title, grid, body, CC.el("div", "cc-hint", "滑鼠移上去或 ← → ↑ ↓ 看解釋與例句　空白鍵 美式發音　Shift+空白鍵 英式　直接打字查新單字　F2 原始頁面　Esc 關閉"))
    show(0)
  } else {
    const empty = CC.el("div", "cc-body")
    if (suggestions.length > 0) {
      empty.append(CC.el("div", "cc-miss", "找不到這個字，你是不是要查："))
      const list = CC.el("div", "cc-guesses")
      for (const word of suggestions) {
        const link = CC.el("a", "cc-guess", word)
        link.href = CC.searchUrl(word)
        list.append(link)
      }
      empty.append(list)
    } else {
      empty.append(CC.el("div", "cc-miss cc-center", "打英文單字，↑ ↓ 選推薦字，Enter 查詢，Esc 關閉"))
    }
    app.append(empty)
  }

  const typing = () => document.activeElement === search.input

  document.addEventListener("keydown", (event) => {
    if (event.isComposing || !document.documentElement.classList.contains("cc-app-on")) return
    if (event.ctrlKey || event.altKey || event.metaKey) return
    if (typing()) {
      // Left alone the box takes the key; with nothing typed over the word,
      // the arrows still move between senses.
      if (!entry || search.input.value !== entry.word || !["ArrowLeft", "ArrowRight"].includes(event.key)) return
    }
    if (!entry) return
    if (event.key === "ArrowRight" || (event.key === "Tab" && !event.shiftKey)) { event.preventDefault(); show(active + 1) }
    else if (event.key === "ArrowLeft" || (event.key === "Tab" && event.shiftKey)) { event.preventDefault(); show(active - 1) }
    else if (event.key === "ArrowDown") { event.preventDefault(); if (active + perRow() < cells.length) show(active + perRow()) }
    else if (event.key === "ArrowUp") { event.preventDefault(); if (active - perRow() >= 0) show(active - perRow()) }
    else if (event.key === " ") { event.preventDefault(); play(event.shiftKey ? "UK" : "US") }
    else if (/^[a-zA-Z]$/.test(event.key)) { search.input.value = ""; search.input.focus() }
  }, true)

  document.body.append(app)
  document.documentElement.classList.add("cc-app-on")
  if (entry) search.input.blur()
  else search.input.focus()
}
