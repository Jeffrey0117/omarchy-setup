// The dictionary as an app of its own. Under the word, a grid of every meaning
// to take the word in at a glance; a cell under the pointer floats a card with
// what it means in full. Below, to read at leisure, a tab for each sense with
// its definitions and examples, which the pointer does not change.
CC.mount = (entry, suggestions) => {
  const app = CC.el("div")
  app.id = CC.APP_ID
  const search = CC.searchBox(entry ? entry.word : "")
  const head = CC.el("div", entry ? "cc-head" : "cc-head cc-big")
  head.append(search.wrap)
  app.append(head)

  const posShort = { verb: "v", noun: "n", adjective: "adj", adverb: "adv", preposition: "prep", conjunction: "conj", pronoun: "pron", exclamation: "excl", determiner: "det", "phrasal verb": "phr v", idiom: "idiom" }
  const posClass = (pos) => "cc-pos-" + (["adverb", "verb", "noun", "adjective"].find((known) => pos.indexOf(known) !== -1) || "other")

  // Every meaning of the word as one flat list, each knowing the tab it is in.
  const meanings = entry ? entry.tabs.flatMap((tab, at) => tab.definitions.map((definition) => ({ tab: at, pos: tab.pos, definition }))) : []
  let active = 0
  let tabButtons = []
  let cells = []
  const body = CC.el("div", "cc-body")
  const card = CC.el("div", "cc-float")
  card.hidden = true

  const play = (region) => {
    if (!entry) return
    const pron = entry.prons.find((known) => known.region === region && known.audio) || entry.prons.find((known) => known.audio)
    if (pron) new Audio(pron.audio).play().catch(() => {})
  }

  const exampleRow = (example) => {
    const row = CC.el("div", "cc-example")
    row.append(CC.el("div", "", example.text))
    if (example.translation) row.append(CC.el("div", "cc-example-zh", example.translation))
    return row
  }

  const drawDefinition = (definition, index) => {
    const block = CC.el("div", "cc-def")
    if (definition.phrase) block.append(CC.el("div", "cc-phrase", definition.phrase))
    const line = CC.el("div", "cc-meaning")
    line.append(CC.el("span", "cc-num", String(index + 1)))
    if (definition.level) line.append(CC.el("span", "cc-level", definition.level))
    if (definition.grammar) line.append(CC.el("span", "cc-gram", definition.grammar))
    line.append(CC.el("span", "", definition.meaning))
    block.append(line)
    if (definition.translation) block.append(CC.el("div", "cc-zh", definition.translation))
    block.append(...definition.examples.map(exampleRow))
    return block
  }

  const show = (index) => {
    if (!entry) return
    active = (index + entry.tabs.length) % entry.tabs.length
    tabButtons.forEach((button, at) => button.classList.toggle("cc-active", at === active))
    cells.forEach((cell, at) => cell.classList.toggle("cc-active", meanings[at].tab === active))
    tabButtons[active].scrollIntoView({ block: "nearest", inline: "center" })
    body.replaceChildren(...entry.tabs[active].definitions.map(drawDefinition))
    body.scrollTop = 0
  }

  // The card for the cell under the pointer: under that cell, or above it
  // when there is no room below, and kept inside the window.
  const float = (cell, meaning) => {
    const definition = meaning.definition
    const line = CC.el("div", "cc-float-meaning")
    if (meaning.pos) line.append(CC.el("span", "cc-t-pos " + posClass(meaning.pos), meaning.pos))
    if (definition.level) line.append(CC.el("span", "cc-level", definition.level))
    line.append(CC.el("span", "", (definition.phrase ? definition.phrase + ": " : "") + definition.meaning))
    card.replaceChildren(line, ...definition.examples.slice(0, 2).map(exampleRow))
    card.hidden = false
    const box = cell.getBoundingClientRect()
    const width = Math.min(440, innerWidth - 24)
    card.style.width = width + "px"
    card.style.left = Math.max(12, Math.min(box.left, innerWidth - width - 12)) + "px"
    const below = box.bottom + 6
    card.style.top = (below + card.offsetHeight > innerHeight - 8 ? Math.max(8, box.top - card.offsetHeight - 6) : below) + "px"
  }

  const drawGrid = () => {
    const grid = CC.el("div", "cc-grid")
    cells = meanings.map((meaning) => {
      const cell = CC.el("button", "cc-cell")
      if (meaning.pos) cell.append(CC.el("span", "cc-t-pos " + posClass(meaning.pos), "(" + (posShort[meaning.pos] || meaning.pos) + ")"))
      cell.append(CC.el("span", "", meaning.definition.translation || meaning.definition.meaning))
      cell.addEventListener("mouseenter", () => float(cell, meaning))
      cell.addEventListener("mouseleave", () => { card.hidden = true })
      cell.addEventListener("click", () => show(meaning.tab))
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

  if (entry) {
    const title = CC.el("div", "cc-title")
    title.append(CC.el("h1", "cc-word", entry.word))
    for (const pron of entry.prons) {
      const button = CC.el("button", "cc-pron", pron.region + (pron.ipa ? "  /" + pron.ipa + "/" : "") + (pron.audio ? "  ▶" : ""))
      button.addEventListener("click", () => play(pron.region))
      title.append(button)
    }
    const tabs = CC.el("div", "cc-tabs")
    tabButtons = entry.tabs.map((tab, index) => {
      const button = CC.el("button", "cc-tab")
      if (index < 9) button.append(CC.el("span", "cc-key", String(index + 1)))
      if (tab.pos) button.append(CC.el("span", "cc-pos", tab.pos))
      button.append(CC.el("span", "", tab.guide))
      button.addEventListener("click", () => show(index))
      return button
    })
    tabs.append(...tabButtons)
    const grid = drawGrid()
    addEventListener("resize", () => fitGrid(grid))
    requestAnimationFrame(() => fitGrid(grid))
    app.append(title, grid, tabs, body, card, CC.el("div", "cc-hint", "滑鼠移到格子看解釋，點一下跳到那個意思　← → 切換　1-9 跳到　↑ ↓ 捲動　空白鍵 發音　直接打字查新單字　F2 原始頁面　Esc 關閉"))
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
    else if (event.key === "ArrowDown") { event.preventDefault(); body.scrollBy({ top: 120 }) }
    else if (event.key === "ArrowUp") { event.preventDefault(); body.scrollBy({ top: -120 }) }
    else if (event.key === " ") { event.preventDefault(); play(event.shiftKey ? "UK" : "US") }
    else if (/^[1-9]$/.test(event.key) && Number(event.key) <= entry.tabs.length) { event.preventDefault(); show(Number(event.key) - 1) }
    else if (/^[a-zA-Z]$/.test(event.key)) { search.input.value = ""; search.input.focus() }
  }, true)

  document.body.append(app)
  document.documentElement.classList.add("cc-app-on")
  if (entry) search.input.blur()
  else search.input.focus()
}
