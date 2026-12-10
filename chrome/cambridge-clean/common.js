// Shared by the content scripts: where things are, and small helpers.
globalThis.CC = {
  DATASET: "english-chinese-traditional",
  APP_ID: "cc-app",
  BAR_ID: "cc-bar",

  searchUrl(word) {
    return "/search/direct/?datasetsearch=" + CC.DATASET + "&q=" + encodeURIComponent(word)
  },

  // An element's text on one line, or "" when there is no such element.
  text(parent, selector) {
    const found = parent ? parent.querySelector(selector) : null
    return found ? found.textContent.replace(/\s+/g, " ").trim() : ""
  },

  el(tag, className, text) {
    const made = document.createElement(tag)
    if (className) made.className = className
    if (text !== undefined) made.textContent = text
    return made
  },

  closeWindow() {
    chrome.runtime.sendMessage({ type: "close-window" })
  }
}
