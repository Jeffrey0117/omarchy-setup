// Puts the app over Cambridge's page once it has loaded. F2 shows the page as
// Cambridge drew it and back again; Esc closes the dictionary's own window.
(() => {
  const root = document.documentElement

  document.addEventListener("keydown", (event) => {
    if (event.isComposing) return
    if (event.key === "Escape") CC.closeWindow()
    else if (event.key === "F2" && document.getElementById(CC.APP_ID)) root.classList.toggle("cc-app-on")
  })

  document.addEventListener("DOMContentLoaded", () => {
    let entry = null
    let suggestions = []
    try {
      entry = CC.extract()
      suggestions = entry ? [] : CC.extractSuggestions()
    } catch (error) {
      entry = null
    }
    // A page that is neither an entry, a "did you mean" list nor the front
    // page (a grammar page, say) is left as Cambridge drew it, without ads.
    const frontPage = /^\/dictionary\/[^/]+\/?$/.test(location.pathname)
    if (entry || suggestions.length > 0 || frontPage || location.pathname.indexOf("/spellcheck/") !== -1) CC.mount(entry, suggestions)
  })
})()
