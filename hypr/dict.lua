-- Dictionary: Super + Shift + D looks the selected word up in Cambridge
-- Dictionary, in a floating window that Esc closes (chrome/dict.sh and the
-- chrome/cambridge-clean extension).
o.bind("SUPER + SHIFT + D", "Dictionary", os.getenv("HOME") .. "/.config/omarchy/chrome/dict.sh")
o.window("chrome-dictionary\\.cambridge\\.org__.*", { float = true, center = true, size = { 900, 640 } })
