-- The lock screen's password is typed in English. The input method keeps one
-- state for everything (fcitx5's ShareInputState=All), so locking while in
-- Chinese left the password field in Chinese too. Nothing announces the lock
-- to hook on, so the lock is asked every few seconds whether it is up, and
-- while it is the input method is switched off. After unlocking it stays
-- English until switched back.
hl.timer(function()
  hl.exec_cmd([[sh -c '[ "$(omarchy-shell lock isLocked 2>/dev/null)" = true ] && fcitx5-remote -c']])
end, { type = "repeat", timeout = 3000 })
