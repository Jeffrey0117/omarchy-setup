.pragma library

// The record of presses, newest last: each its caps, when, and how many times
// in a row.

var most = 60
// Presses of the same keys this close together are one line and a count.
var runGap = 2500

function add(history, caps, now) {
  var list = history.slice()
  var last = list.length > 0 ? list[list.length - 1] : null
  if (last && now - last.t <= runGap && last.caps.join("\n") === caps.join("\n")) {
    list[list.length - 1] = { t: now, caps: last.caps, count: last.count + 1 }
  } else {
    list.push({ t: now, caps: caps, count: 1 })
  }
  while (list.length > most) list.shift()
  return list
}

// Without the newest press if it came within `window` of now: the shortcut
// that opened the record is not part of what it is opened to look at.
function withoutOpener(history, now, window) {
  var last = history.length > 0 ? history[history.length - 1] : null
  if (!last || now - last.t > window) return history
  if (last.count > 1) return history.slice(0, -1).concat([{ t: last.t, caps: last.caps, count: last.count - 1 }])
  return history.slice(0, -1)
}

function pad(number) {
  return number < 10 ? "0" + number : String(number)
}

// How long ago, said shortly; a press over an hour old by the clock instead.
function ago(then, now) {
  var seconds = Math.max(0, Math.round((now - then) / 1000))
  if (seconds < 3) return "剛剛"
  if (seconds < 60) return seconds + " 秒前"
  if (seconds < 3600) return Math.floor(seconds / 60) + " 分鐘前"
  var date = new Date(then)
  return pad(date.getHours()) + ":" + pad(date.getMinutes())
}
