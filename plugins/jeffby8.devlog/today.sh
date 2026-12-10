#!/bin/bash
# Brings the dev log up to date and prints what the bar and its card show, as
# JSON: today's totals, today's projects by time, and the last seven days.
# The log itself is made by ~/.claude/scripts/devlog.js (from myclaudeset).
script="$HOME/.claude/scripts/devlog.js"
[[ -r $script ]] || { echo '{"missing":true}'; exit 0; }
node "$script" >/dev/null 2>&1
days="$HOME/.claude/devlog/days"
today="$(date +%F)"
week="[]"
for back in 6 5 4 3 2 1 0; do
  date="$(date -d "-$back day" +%F)"
  min=0
  [[ -r $days/$date.json ]] && min="$(jq -r '.presentMin // 0' "$days/$date.json" 2>/dev/null || echo 0)"
  week="$(jq -c --arg d "$date" --argjson m "${min:-0}" '. + [{date: $d, min: $m}]' <<<"$week")"
done
if [[ -r $days/$today.json ]]; then
  jq -c --argjson week "$week" '{
    present: (.presentMin // 0), ai: (.aiMin // 0), turns: (.turns | length), commits: (.commits | length),
    projects: ([.turns[] | {project, min: ((.end - .start) / 60000)}] | group_by(.project)
      | map({name: (.[0].project | tostring | .[0:40]), min: (map(.min) | add | round), turns: length})
      | sort_by(-.min) | .[0:6]),
    week: $week }' "$days/$today.json"
else
  jq -c -n --argjson week "$week" '{present: 0, ai: 0, turns: 0, commits: 0, projects: [], week: $week}'
fi
