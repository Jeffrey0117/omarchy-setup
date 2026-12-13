# An answer is seen as it is written

2026-12-13. Jeff: "我們 U 面板有可能回應跟終端機相同、直接出現嗎，慢慢產生那樣" — approved as below.

## Why it was whole or nothing

The list reads each session's record (`~/.claude/projects/*/<id>.jsonl`) every three seconds.
Claude Code writes a piece of an answer there only once the piece is whole (measured on a live
session: one line per finished block, nothing partial). The words still coming exist only on
the terminal's screen.

## What is done

1. **A session kept in tmux (`ct`)**: while it is the one on show and at work, its screen is
   read every 300 ms (`helper/sessions live <tmux>`: the pane's width, then `capture-pane`
   with 300 lines of history; 9 ms a read). `src/Live.js` takes the last piece under a `●`
   that is words and not a tool, puts back together the lines the terminal broke to fit its
   width, and the panel sets them plain under what is on show. Once the record has that
   answer (`Live.same`), they give way to it, set as any answer is. The view goes down with
   the words while its end is in view.
2. **A session in a window of its own**: its screen cannot be read. While it is the one on
   show and at work the record is read every second instead of every three (a read takes
   about 190 ms, so not oftener), and an answer that comes in while looked at is typed out,
   in at most a second and a half. Not typed out when it was just watched being written, nor
   with animations turned off.

## Known limits

- The words read off the screen are the terminal's: tables and bold as it draws them, set in
  the reading face. They change look once, when the answer is whole.
- While it thinks there is nothing on the screen to read.
- Words gone from the screen and not on record six seconds later are dropped.

## Checking it

`node --test plugins/jeffby8.window-titles/tests/` (live.test.js). From outside, with the
list up: `omarchy-shell window-titles writing` says what is being read off the screen.
