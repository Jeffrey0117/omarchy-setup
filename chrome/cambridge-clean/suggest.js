// The search box: suggestions as the word is typed, from the dictionary's own
// autocomplete, so a word half remembered or half typed can be picked.
CC.searchBox = (initial) => {
  const wrap = CC.el("div", "cc-search")
  const input = CC.el("input")
  input.type = "text"
  input.spellcheck = false
  input.autocomplete = "off"
  input.placeholder = "查單字"
  input.value = initial || ""
  const list = CC.el("ul", "cc-suggest")
  wrap.append(input, list)

  let words = []
  let picked = -1
  let asked = 0
  let timer = 0
  let guessTimer = 0

  const draw = () => {
    list.replaceChildren(...words.map((word, index) => {
      const item = CC.el("li", index === picked ? "cc-picked" : "", word)
      item.addEventListener("mousedown", (event) => { event.preventDefault(); go(word) })
      return item
    }))
    list.hidden = words.length === 0
  }

  const go = (word) => {
    const wanted = String(word || "").trim()
    if (wanted) location.href = CC.searchUrl(wanted)
  }

  const ask = async () => {
    const typed = input.value.trim()
    const mine = ++asked
    if (typed.length < 2) { words = []; picked = -1; draw(); return }
    try {
      const response = await fetch("/autocomplete/amp?dataset=" + CC.DATASET + "&q=" + encodeURIComponent(typed))
      const found = response.ok ? await response.json() : []
      if (mine !== asked) return
      words = (Array.isArray(found) ? found : []).map((entry) => String(entry.word || "")).filter(Boolean).slice(0, 8)
    } catch (error) {
      if (mine !== asked) return
      words = []
    }
    picked = -1
    draw()
    clearTimeout(guessTimer)
    guessTimer = setTimeout(() => guess(typed, mine), 320)
  }

  // Autocomplete only finishes a word typed right so far. Once the typing
  // rests, the dictionary's spelling guesses for a word typed wrong join them.
  const guess = async (typed, mine) => {
    if (typed.length < 3 || words.some((word) => word.toLowerCase() === typed.toLowerCase())) return
    try {
      const response = await fetch("/spellcheck/" + CC.DATASET + "/?q=" + encodeURIComponent(typed))
      if (!response.ok || mine !== asked) return
      const page = new DOMParser().parseFromString(await response.text(), "text/html")
      const scope = page.querySelector("#page-content, main, .page") || page
      const guesses = CC.guessesIn(scope).filter((word) => !words.includes(word))
      if (mine !== asked || guesses.length === 0) return
      // Spelling guesses first: a prefix match of a misspelt word is rarely it.
      words = guesses.slice(0, 5).concat(words).slice(0, 8)
      draw()
    } catch (error) {
      // No guesses, then; what autocomplete found stays.
    }
  }

  input.addEventListener("input", () => {
    clearTimeout(timer)
    timer = setTimeout(ask, 140)
  })

  input.addEventListener("keydown", (event) => {
    if (event.isComposing) return
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      if (words.length === 0) return
      event.preventDefault()
      event.stopPropagation()
      const step = event.key === "ArrowDown" ? 1 : -1
      picked = (picked + step + words.length + (picked === -1 && step === -1 ? 1 : 0)) % words.length
      draw()
    } else if (event.key === "Enter") {
      event.preventDefault()
      go(picked >= 0 ? words[picked] : input.value)
    }
  })

  input.addEventListener("blur", () => { words = []; picked = -1; draw() })
  draw()
  return { wrap, input }
}
