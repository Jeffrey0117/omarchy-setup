.pragma library

// Which answers have not been read. Whether an answer was looked at cannot
// be told from outside, so nothing here guesses: every turn that ends leaves
// its session unread, and it is read only by being marked so by hand or by
// the next thing being said to it, which shows as the session at work again.
// One thing is not a guess: a turn that ends while its session is the one
// being looked at (the caller says which) was seen to end, and is read.
// Looking at it any later reads nothing.
// A session is known by its id; a window whose session has not been made out
// yet, by its address, and what was kept by address moves to the id once it is.

function keyOf(one) {
  return String((one && (one.id || one.address)) || "")
}

function atOf(unread, id, address) {
  return Number((id && unread[id]) || (address && unread[address])) || 0
}

// One round over the sessions that are not closed. working: key to when it
// was first seen at work; unread: key to when its turn ended. Gives both
// anew, and the sessions whose turn ended this round with how long it took.
// lookedAt: given a session, whether it is the one looked at now; left out,
// none is.
function step(working, unread, sessions, now, lookedAt) {
  var nextWorking = {}
  var nextUnread = {}
  var came = []
  for (var kept in unread) nextUnread[kept] = unread[kept]
  for (var i = 0; i < sessions.length; i++) {
    var one = sessions[i]
    var key = keyOf(one)
    if (!key) continue
    var since = working[key]
    if (one.id && one.address) {
      if (since === undefined) since = working[one.address]
      if (nextUnread[one.address] !== undefined) {
        if (nextUnread[key] === undefined) nextUnread[key] = nextUnread[one.address]
        delete nextUnread[one.address]
      }
    }
    if (one.busy) {
      nextWorking[key] = since === undefined ? now : since
      delete nextUnread[key]
    } else if (since !== undefined) {
      var watched = !!lookedAt && !!lookedAt(one)
      if (watched) delete nextUnread[key]
      else nextUnread[key] = now
      came.push({ one: one, worked: now - since, watched: watched })
    }
  }
  return { working: nextWorking, unread: nextUnread, came: came }
}

function prune(unread, sessions) {
  var live = {}
  for (var i = 0; i < sessions.length; i++) {
    if (sessions[i].id) live[sessions[i].id] = true
    if (sessions[i].address) live[sessions[i].address] = true
  }
  var next = {}
  for (var key in unread) if (live[key]) next[key] = unread[key]
  return next
}

function without(unread, one) {
  var next = {}
  for (var key in unread) if (key !== one.id && key !== one.address) next[key] = unread[key]
  return next
}
