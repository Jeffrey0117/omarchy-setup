# An answer is unread until it is marked read or answered

Asked 2026-12-11: opening the sessions list (Super + U) should show the answers
not yet looked at, and it did not. "Read" was a guess at whether the answer had
been seen, and the guess was often wrong.

## What was wrong

Unread was kept by window, in memory, and only for a turn that ended while its
window was not focused and had run 8 seconds or more. It was dropped as soon as
the window had the focus (passing through a workspace was enough), after 1.5
seconds on show in the list, or when Tab left it. A session with no window was
never unread. A shell restart forgot all of it.

## Approaches

1. **Guess better** (focus held for some seconds, the list scrolled to the end).
   Still a guess; the same complaint in another place.
2. **Only what the user does counts** (picked). A turn that ends is unread;
   marking it read, or saying the next thing to it, reads it. One more key press
   for an answer glanced at and not answered, and none read by mistake.
3. Unread kept by the list alone. Dropped: the labels and the bar would say
   something else than the list.

## What it does

- **One state for all** (`src/Unread.js`, held in `Main.qml` as `unread`): the
  list, the windows' labels and the bar's count read the same thing. By session
  id; by window address until the helper has matched the window to its session,
  then moved to the id.
- **Unread**: every turn that ends, whatever its length, with a window or in
  the background, except the one being looked at as it ends (below).
- **Read as it ends** (added the same day, asked: "this window I have read five
  hundred times and it is still unread"): a turn that ends while its session is
  the one looked at is read already. Looked at means the window in use, or,
  with the list up, the session chosen in it. Only that moment counts: going to
  the window or choosing the session any later reads nothing, so this is not
  the old guess by focus.
- **Read**:
  - the list: Ctrl + R, or the `✓ 標為已讀` button by the session's name;
  - a window: a click on the `未讀` badge of its label, or Super + Shift + U
    (`omarchy-shell window-titles read`);
  - saying the next thing to it, from the list or in its own terminal (seen as
    the session at work again).
- Being chosen in the list, Tab, or the window's focus no longer read anything.
- **Kept** in `~/.local/state/omarchy-setup/session-unread.json`. An entry goes
  when its session is closed.
- The notification on a turn's end is as before: only for a window not focused,
  after 8 seconds or more.

## Limits

- A turn that ends while the shell is not running is not noticed.
- A session at work again for a reason of its own (a background task reporting
  in) counts as answered, since that is how an answer typed in a terminal is
  told.
- A session in the background is asked about every 20 seconds (3 with the list
  up), so its turn's end shows that much later.

## Checked

- `node --test plugins/jeffby8.window-titles/tests/` (10 cases on `Unread.js`).
- `qmllint` on Main, SessionsPanel and TitleLabel.
