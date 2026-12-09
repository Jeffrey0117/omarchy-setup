-- Big Type: a large input box over the focused window, in the middle of the
-- screen's height (the jeffby8.bigtype shell plugin). Super + Z shows it and
-- puts it away; Enter pastes what was typed into that window.
local bigtype = os.getenv("HOME") .. "/.config/omarchy/plugins/jeffby8.bigtype/bigtype.sh open"
o.bind("SUPER + Z", "Big Type", bigtype)
o.bind("SUPER + APOSTROPHE", "Big Type", bigtype)
