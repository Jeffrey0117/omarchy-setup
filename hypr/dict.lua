-- Dictionary: Super + Shift + D looks the selected word up in Cambridge
-- Dictionary, in a floating window that Esc closes (chrome/dict.sh and the
-- chrome/cambridge-clean extension).
o.bind("SUPER + SHIFT + D", "Dictionary", os.getenv("HOME") .. "/.config/omarchy/chrome/dict.sh")

-- The window's size suits a 1366x768 screen. A machine with another screen
-- says its own in ~/.config/hypr/dict-local.lua, which is not in the repo:
--   return { size = { 1100, 1000 } }
local found, own = pcall(require, "hypr.dict-local")
local size = found and type(own) == "table" and own.size or { 900, 700 }
o.window("chrome-dictionary\\.cambridge\\.org__.*", { float = true, center = true, size = size })
