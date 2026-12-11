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

## Changed 2026-12-12

Asked for after trying it: the list is not to be drawn in to its faces at an
edge, and Ctrl + K then ↑ is to make it a window in the workspace.

- At an edge the card is as large as in the middle, list and all; only where
  it stands and the dimming differ.
- `panelSide: 2` is the window: the card is moved (its `parent`) from the
  panel over the desktop into a `FloatingWindow` titled `Claude 對話清單`,
  which Hyprland sets out like any other. The panel then takes neither keys
  nor clicks.
- As a window the list stays up: going to a session, a change of workspace
  and Escape leave it. Super + U goes to it when another window is in use and
  puts it away when it is the one in use; closing the window puts it away.
- An answer whose turn ends counts as looked at through the list only while
  the list's window is the one in use.
- The scroll arrows are let go: they are placed by screen position, which a
  window does not give.

Checked: a copy of the panel run for a few seconds on the desktop by a second
quickshell, as a floating window that did not take the keyboard and then at
the right edge, both captured and looked at; `qmllint` on Main and
SessionsPanel; the tests.
