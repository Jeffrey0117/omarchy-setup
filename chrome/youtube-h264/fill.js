// Turns the window-filling player (fill.css) on for watch pages and off
// elsewhere, and lets the ` key switch it, to get at the title, description
// and comments. The choice is kept for next time.
(() => {
  const key = "ytLiteFill"
  const wanted = () => localStorage.getItem(key) !== "off"
  const watching = () => location.pathname === "/watch"

  function apply() {
    const fill = watching() && wanted()
    document.documentElement.toggleAttribute("data-yt-fill", fill)
    // The player lays out its controls again when the window changes size.
    window.dispatchEvent(new Event("resize"))
  }

  function typing(target) {
    if (!target) return false
    const tag = target.tagName
    return tag === "INPUT" || tag === "TEXTAREA" || target.isContentEditable
  }

  document.addEventListener("keydown", (event) => {
    if (event.key !== "`" || event.ctrlKey || event.altKey || event.metaKey || typing(event.target)) return
    if (!watching()) return
    localStorage.setItem(key, wanted() ? "off" : "on")
    apply()
    event.preventDefault()
  }, true)

  // YouTube moves between pages without loading one.
  document.addEventListener("yt-navigate-finish", apply)
  window.addEventListener("popstate", apply)
  document.addEventListener("DOMContentLoaded", apply)
  apply()
})()
