-- A monitor plugged in or taken away: what was tuned for the screens now
-- connected is put back (the sessions list's size, Big Type's letters, the
-- dictionary window's size), and what was in use is kept for the screens just
-- left. bin/screen-profile does it and says more. Also once as the config is
-- read, so a change made while Hyprland was not running is caught.
local profile = os.getenv("HOME") .. "/.local/bin/screen-profile"
local function fit()
  hl.exec_cmd(profile)
end
hl.on("monitor.added", fit)
hl.on("monitor.removed", fit)
fit()
