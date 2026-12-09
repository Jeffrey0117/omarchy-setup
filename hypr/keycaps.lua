-- Keycaps (the jeffby8.keycaps shell plugin): the keys that are easy to press
-- without meaning to, modifiers, shortcuts and function keys. It reads the
-- keyboard from login on, asking for the password once then.
-- Super + Shift + H looks back at the last ones pressed.
-- Super + Shift + K shows them as they are pressed, and stops showing them.
o.bind("SUPER + SHIFT + H", "最近按的特殊鍵", "omarchy-shell keycaps history")
o.bind("SUPER + SHIFT + K", "顯示按下的按鍵", "omarchy-shell keycaps toggle")
