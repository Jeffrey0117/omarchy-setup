-- Big Type: a large input box over the focused window, in the middle of the
-- screen's height (the jeffby8.bigtype shell plugin). Super + Z shows it and
-- puts it away; Enter pastes what was typed into that window.
local bigtype = os.getenv("HOME") .. "/.config/omarchy/plugins/jeffby8.bigtype/bigtype.sh open"
o.bind("SUPER + Z", "大字輸入", bigtype)
o.bind("SUPER + APOSTROPHE", "大字輸入", bigtype)

-- After Enter pastes the text, a second Enter pressed straight away is meant to
-- send it. Claude Code takes a Return that close to a paste as part of the
-- paste, and one pressed before the paste lands is sent ahead of it. So while
-- the paste settles, send.sh switches to this submap: Enter is held back here
-- and noted in a file, and send.sh presses it once the paste is safely in.
-- Every other key goes to the window as usual.
local function note_enter()
  local dir = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
  local f = io.open(dir .. "/jeffby8-bigtype-enter", "w")
  if f then f:close() end
end
hl.define_submap("bigtype-send", function()
  hl.bind("Return", note_enter)
  hl.bind("KP_Enter", note_enter)
end)
