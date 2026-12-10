#!/bin/bash
# Paste text into the focused window, then optionally press Return.
# Usage: send.sh <text> <submit: 1|0>
text="${1:-}"
submit="${2:-0}"
[[ -n $text ]] || exit 0

# Enter only pastes and Ctrl+Enter also sends, unless "submitOnEnter" is true
# in ~/.config/omarchy/bigtype.json, which swaps the two.
if [[ $(jq -r '.submitOnEnter // false' "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/bigtype.json" 2>/dev/null) != true ]]; then
  if [[ $submit == 1 ]]; then submit=0; else submit=1; fi
fi

# Opened over the sessions list (Super + U): the text goes into its line, and
# is sent from there when asked. No paste, so the clipboard is left alone.
if [[ ${3:-} == sessions ]]; then
  omarchy-shell window-titles put "$text" "$submit" >/dev/null 2>&1
  exit 0
fi

# Remember a text clipboard so it can be put back afterwards.
old=""
had_text=0
if timeout 0.2 wl-paste --list-types 2>/dev/null | grep -q '^text/plain'; then
  old="$(timeout 0.2 wl-paste --no-newline --type text/plain 2>/dev/null)" && had_text=1
fi

# The gap Claude Code needs between a paste and a Return, or it takes the
# Return as part of the paste. Tune with "submitDelay" in bigtype.json.
delay="$(jq -r '.submitDelay // empty' "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/bigtype.json" 2>/dev/null)"
[[ $delay =~ ^[0-9]*\.?[0-9]+$ ]] || delay=0.2

# When this only pastes, an Enter pressed before the paste has settled is held
# back by the bigtype-send submap (hypr/bigtype.lua) and pressed below at the
# right moment, so Enter, Enter in quick succession pastes and sends.
enter_mark="${XDG_RUNTIME_DIR:-/tmp}/jeffby8-bigtype-enter"
holding=0
release_enter() {
  [[ $holding == 1 ]] || return 0
  holding=0
  hyprctl dispatch 'hl.dsp.submap("reset")' >/dev/null 2>&1
}
if [[ $submit != 1 ]]; then
  rm -f "$enter_mark"
  hyprctl dispatch 'hl.dsp.submap("bigtype-send")' >/dev/null 2>&1 && holding=1
  trap release_enter EXIT
fi

printf '%s' "$text" | wl-copy --type text/plain --sensitive --foreground &
copy_pid=$!

# Paste as soon as the box is gone and the window has the keyboard back.
for _ in $(seq 1 30); do
  hyprctl layers 2>/dev/null | grep -q jeffby8-bigtype || break
  sleep 0.01
done
sleep 0.04
wtype -M shift -k Insert -m shift 2>/dev/null || true

if [[ $submit == 1 ]]; then
  sleep "$delay"
  wtype -k Return 2>/dev/null || true
elif [[ $holding == 1 ]]; then
  sleep "$delay"
  # From here a real Enter is late enough to go straight to the window.
  release_enter
  if [[ -e $enter_mark ]]; then
    rm -f "$enter_mark"
    wtype -k Return 2>/dev/null || true
  fi
fi

sleep 0.2
kill "$copy_pid" 2>/dev/null || true

if [[ $had_text == 1 && -n $old ]]; then
  printf '%s' "$old" | wl-copy --type text/plain
fi
