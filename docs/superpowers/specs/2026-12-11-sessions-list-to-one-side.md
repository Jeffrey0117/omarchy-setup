# The sessions list set to one side

Asked for 2026-12-11: the list in the middle, on the left or on the right, to
see what is on the screen behind it.

## What it does

- Ctrl + K, then ← or →: the list stands on that half of the screen. It is
  no wider than half the screen, its column of sessions is drawn in to the
  faces alone (the name of the chosen one is over its answer as before), and
  the desktop behind is not dimmed.
- Ctrl + K, then ↓: back in the middle, as it was, the desktop dimmed.
- Where it stands is kept: `panelSide` in `~/.config/omarchy/window-titles.json`
  (-1 left, 0 middle, 1 right), read live like the other two settings there.
- The keyboard still belongs to the list while it is up: what is behind is
  for looking at.

## How

- The card is placed by x and y in place of being anchored to the middle, and
  scaled from the edge it stands at so that edge stays 20 off the screen's.
- To one side, the rows' name, time, preview, unread dot and tray headings are
  hidden; the input-method mark, which sits under the list, goes to the end
  of the heading line.

## Checked

- The panel drawn offscreen (a copy with PanelWindow swapped for a Rectangle,
  three made-up sessions, 1920×1080, zoom 1.3) in the middle and on each
  side, and the three pictures looked at.
- `qmllint` on SessionsPanel; `node --test plugins/jeffby8.window-titles/tests/`.

## Note

The commit also carries the footer's keys set out to wrap (a Flow), which
another session had left uncommitted in the same file.
