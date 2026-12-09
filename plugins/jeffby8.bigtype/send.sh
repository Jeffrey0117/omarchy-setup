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

# Remember a text clipboard so it can be put back afterwards.
old=""
had_text=0
if timeout 0.2 wl-paste --list-types 2>/dev/null | grep -q '^text/plain'; then
  old="$(timeout 0.2 wl-paste --no-newline --type text/plain 2>/dev/null)" && had_text=1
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
  # Claude Code takes a Return that follows a paste too closely as part of the
  # paste, so leave a gap. Tune with "submitDelay" in ~/.config/omarchy/bigtype.json.
  delay="$(jq -r '.submitDelay // empty' "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/bigtype.json" 2>/dev/null)"
  [[ $delay =~ ^[0-9]*\.?[0-9]+$ ]] || delay=0.2
  sleep "$delay"
  wtype -k Return 2>/dev/null || true
fi

sleep 0.2
kill "$copy_pid" 2>/dev/null || true

if [[ $had_text == 1 && -n $old ]]; then
  printf '%s' "$old" | wl-copy --type text/plain
fi
