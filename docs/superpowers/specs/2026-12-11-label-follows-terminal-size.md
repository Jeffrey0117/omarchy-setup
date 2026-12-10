# The windows' labels follow the terminal's size; one key brings open terminals to it

Asked 2026-12-11: the label under each window was too small, and changing the
terminal's size in the font panel (Super + Y) did not change it; nor did the
terminals already open follow.

## What it does

- **Label.** `jeffby8.window-titles` reads `font=…:size=N` from
  `~/.config/foot/foot.ini` (watched, and poked by `font set` through
  `omarchy-shell window-titles labelFont`). A label's letters are
  `round(N × 96 / 72)` pixels, never under the shell's small text, at most 30.
  The badge is nine tenths of that; the pill's height follows.
- **Open terminals.** In the font panel, **A** keeps the size as the default and
  runs `font apply <size>`. foot reads its config only when a window opens, so
  each open foot window is sent foot's own zoom keys (Ctrl =, Ctrl -) with
  `hl.dsp.send_key_state`, without the focus moving. foot keeps those keys, so
  nothing reaches the program inside. The size a window has is told from its
  columns; presses stop once a character is as wide as the wanted size makes it.
- Enter and T are as before: nothing open is touched unless A is pressed.

## Limits

- Only the size: a terminal keeps the font family it was opened with.
- Two sizes half a point apart can give the same character width; a window may
  end half a point off. A terminal whose shell cannot be found is passed over.
- `font apply` does nothing if `font-size-adjustment` is set in foot.ini, since
  a press is then not half a point.

## Checked

On a hidden test terminal: 9 → 14 → 6.5 → 22 → 9 each ended at the wanted
character width (7, 11, 5, 18, 7 px), with the focus left where it was.
Label: 12 px at size 9, 17 px at size 13, back to 12.
