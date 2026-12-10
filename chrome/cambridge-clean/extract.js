// Reads the entry out of Cambridge's page into plain data: the word, how it
// is said, and its senses, each to be a tab. Returns null when the page holds
// no entry this knows how to read, and the page is then left as it is.
CC.extract = () => {
  const entries = Array.from(document.querySelectorAll(".entry-body__el"))
  if (entries.length === 0) return null

  const pronOf = (entry, region) => {
    const node = entry.querySelector(".pos-header ." + region + ".dpron-i") || entry.querySelector("." + region + ".dpron-i")
    if (!node) return null
    const source = node.querySelector('source[type="audio/mpeg"]')
    const ipa = CC.text(node, ".ipa")
    const audio = source ? source.getAttribute("src") : ""
    return ipa || audio ? { region: region.toUpperCase(), ipa, audio } : null
  }

  const definitionOf = (block) => {
    const phraseBlock = block.closest(".phrase-block")
    const translation = block.querySelector(".def-body > .trans")
    return {
      phrase: phraseBlock ? CC.text(phraseBlock, ".phrase-title") : "",
      level: CC.text(block, ".def-info .epp-xref"),
      grammar: CC.text(block, ".def-info .gram"),
      meaning: CC.text(block, ".def").replace(/:$/, "").trim(),
      translation: translation ? translation.textContent.replace(/\s+/g, " ").trim() : "",
      examples: Array.from(block.querySelectorAll(".def-body .examp")).map((example) => ({
        text: CC.text(example, ".eg"),
        translation: CC.text(example, ".trans")
      })).filter((example) => example.text)
    }
  }

  let word = ""
  const prons = []
  const tabs = []

  for (const entry of entries) {
    word = word || CC.text(entry, ".headword") || CC.text(entry, ".hw")
    const pos = CC.text(entry, ".pos-header .pos") || CC.text(entry, ".pos")
    for (const region of ["uk", "us"]) {
      const pron = pronOf(entry, region)
      if (pron && !prons.some((known) => known.region === pron.region)) prons.push(pron)
    }
    const senses = Array.from(entry.querySelectorAll(".dsense"))
    const groups = senses.length > 0 ? senses : [entry]
    groups.forEach((sense, index) => {
      const definitions = Array.from(sense.querySelectorAll(".def-block")).map(definitionOf).filter((d) => d.meaning || d.translation)
      if (definitions.length === 0) return
      const guide = CC.text(sense, ".dsense_h .guideword span") || CC.text(sense, ".guideword span")
      const short = definitions[0].translation.split(/[;；,，(（]/)[0].trim()
      tabs.push({ pos, guide: guide || short || String(index + 1), definitions })
    })
  }

  if (!word) word = CC.text(document, "h1")
  return tabs.length > 0 ? { word, prons, tabs } : null
}

// A "did you mean" page: the words it offers, or [] when it is not one.
CC.extractSuggestions = () => {
  return location.pathname.indexOf("/spellcheck/") === -1 ? [] : CC.guessesIn(document)
}

// The words a "did you mean" page offers, read from that page.
CC.guessesIn = (page) => {
  const seen = new Set()
  const words = []
  for (const link of page.querySelectorAll('a[href*="/search/"], a[href*="/dictionary/' + CC.DATASET + '/"]')) {
    const word = link.textContent.replace(/\s+/g, " ").trim()
    if (!word || word.length > 40 || seen.has(word) || link.closest("header, footer, nav")) continue
    seen.add(word)
    words.push(word)
  }
  return words.slice(0, 24)
}
