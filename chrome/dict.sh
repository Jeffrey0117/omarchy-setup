#!/bin/bash
# Looks a word up in Cambridge Dictionary (English to Traditional Chinese), in
# a floating window of its own: the word given, or else the text selected if it
# reads as a word or short phrase, or else the dictionary's front page with the
# search box ready. Needs the cambridge-clean extension loaded in Chrome for
# the page to be only the entry.
dataset="english-chinese-traditional"
site="https://dictionary.cambridge.org"

word="${*:-}"
if [[ -z $word ]]; then
  picked="$(timeout 1 wl-paste --primary --no-newline 2>/dev/null | head -c 200)"
  picked="${picked#"${picked%%[![:space:]]*}"}"
  picked="${picked%"${picked##*[![:space:]]}"}"
  [[ ${#picked} -le 40 && $picked =~ ^[A-Za-z][A-Za-z\'\ -]*$ ]] && word="$picked"
fi

if [[ -n $word ]]; then
  url="$site/search/direct/?datasetsearch=$dataset&q=$(jq -rn --arg w "$word" '$w | @uri')"
else
  url="$site/dictionary/$dataset/"
fi

# One dictionary window at a time: the one open gives way to the new word.
while read -r address; do
  [[ -n $address ]] && hyprctl dispatch "hl.dsp.window.close({ window = \"address:$address\" })" >/dev/null
done < <(hyprctl -j clients | jq -r '.[] | select(.class | startswith("chrome-dictionary.cambridge.org__")) | .address')

exec omarchy-launch-webapp "$url"
