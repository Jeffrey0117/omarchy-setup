-- Super + U: every Claude Code session open, on any workspace, to pick one and
-- go to it.
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")
local real = io.popen("readlink -f '" .. here .. "/sessions.lua'"):read("*l")
local menu = real:match("^(.*)/hypr/[^/]*$") .. "/bin/sessions-menu"

o.bind("SUPER + U", "Claude sessions", menu)
