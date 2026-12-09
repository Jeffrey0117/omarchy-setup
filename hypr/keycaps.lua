-- Keycaps: the keys being pressed, shown as small keycaps at the bottom of
-- the screen (the jeffby8.keycaps shell plugin). Super + Shift + K turns it on,
-- asking for the password it needs to read the keyboard, and off again. It
-- shows every key, passwords too, so it is off until asked for.
o.bind("SUPER + SHIFT + K", "Show pressed keys", "omarchy-shell keycaps toggle")
