-- Show Me The Key: the keys being pressed, shown on screen.
-- Super + Shift + K starts it, asking for the password it needs to read the
-- keyboard, and stops it again. It shows every key, passwords too, so it is
-- off until asked for.

-- The strip of keys: floating in the bottom-left corner of every workspace,
-- never taking the focus from the window being typed in.
o.window({ class = "^one\\.alynx\\.showmethekey$", title = "^Floating Window - Show Me The Key$" }, {
  float = true,
  pin = true,
  no_initial_focus = true,
  no_focus = true,
  no_dim = true,
  border_size = 0,
  size = { 560, 84 },
  move = { 40, "(monitor_h-window_h-70)" },
})

-- Its settings window, when opened from the app launcher.
o.window({ class = "^one\\.alynx\\.showmethekey$", title = "^Show Me The Key$" }, { float = true, center = true })

-- pkill matches the first 15 letters of a program's name, hence the short one.
o.bind("SUPER + SHIFT + K", "Show pressed keys", "pkill -x showmethekey-gt || uwsm-app -- showmethekey-gtk --no-app-win --no-clickable")
