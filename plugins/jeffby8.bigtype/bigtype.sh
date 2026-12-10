#!/bin/bash
# Big Type: shows or puts away the big input box over the focused window.
# Usage: bigtype.sh open
# The plugin also calls `closed` and `remember`, which no longer do anything.

# The first input method in the Fcitx profile that is not a plain keyboard.
default_im() {
  grep -m1 -E '^Name=' <(grep -E '^Name=' "${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile" 2>/dev/null | grep -v -E '^Name=(keyboard-|Default$)') | cut -d= -f2
}

# Where the focused window sits on its screen, with its address, title and
# the colour the window-titles plugin gave its border, if any.
target_json() {
  local t address tint
  # With the sessions list (Super + U) on show, the text is for its line.
  t="$(omarchy-shell window-titles zone 2>/dev/null)"
  if [[ $t == *'"into"'* ]]; then printf '%s' "$t"; return; fi
  t="$(hyprctl -j activewindow 2>/dev/null | jq -c --argjson m "$(hyprctl -j monitors 2>/dev/null)" \
    '. as $w | ($m[] | select(.id==$w.monitor)) as $mon | {x:($w.at[0]-$mon.x), y:($w.at[1]-$mon.y), w:$w.size[0], h:$w.size[1], address:$w.address, title:($w.title | sub("^[^\\p{L}\\p{N}]+"; ""))}' 2>/dev/null)"
  [[ $t == \{*\} ]] || t='{}'
  address="$(jq -r '.address // empty' <<<"$t")"
  if [[ $address =~ ^0x[0-9a-fA-F]+$ ]]; then
    tint="$(hyprctl getprop "address:$address" active_border_color 2>/dev/null | head -1 | cut -d' ' -f1)"
    [[ $tint =~ ^[0-9a-fA-F]{8}$ ]] && t="$(jq -c --arg tint "#${tint:2}" '. + {tint:$tint}' <<<"$t")"
  fi
  printf '%s' "$t"
}

case "${1:-}" in
  open)
    if hyprctl layers 2>/dev/null | grep -q jeffby8-bigtype; then
      omarchy-shell shell hide jeffby8.bigtype >/dev/null 2>&1
      exit 0
    fi
    # Always start in the Chinese input method; Shift switches to English.
    # Needs ShareInputState=All in Fcitx, so the state set here is the box's too.
    want="$(default_im)"
    [[ -n $want ]] && fcitx5-remote -s "$want" 2>/dev/null &
    omarchy-shell shell summon jeffby8.bigtype "$(target_json)" >/dev/null 2>&1 ;;
  closed|remember)
    : ;;
  *)
    echo "Usage: bigtype.sh open" >&2; exit 1 ;;
esac
