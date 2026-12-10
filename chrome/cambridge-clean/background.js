// Esc in the dictionary's own window closes it. A tab in an ordinary browser
// window is left alone.
chrome.runtime.onMessage.addListener((message, sender) => {
  if (!message || message.type !== "close-window" || !sender.tab) return
  chrome.windows.get(sender.tab.windowId, (found) => {
    if (chrome.runtime.lastError || !found) return
    if (found.type === "app" || found.type === "popup") chrome.windows.remove(found.id)
  })
})
