#!/bin/bash
# Names the workspace in use, for the bar's workspace tab.
# Usage: workspace-name.sh ask            a small terminal asks for the name
#        workspace-name.sh set <id> <name>   an empty name takes it away
names="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/workspace-names.json"
self="$(readlink -f "$0")"

write_name() {
  local id="$1" name="$2" next
  [[ $id =~ ^[0-9]+$ ]] || { echo "not a workspace: $id" >&2; exit 1; }
  [[ -s $names ]] || echo '{}' > "$names"
  if [[ -n $name ]]; then
    next="$(jq --arg id "$id" --arg name "$name" '.[$id] = $name' "$names")" || exit 1
  else
    next="$(jq --arg id "$id" 'del(.[$id])' "$names")" || exit 1
  fi
  printf '%s\n' "$next" > "$names"
}

case "${1:-}" in
  set)
    write_name "${2:-}" "${3:-}" ;;
  ask)
    id="$(hyprctl -j activeworkspace | jq -r .id)"
    exec setsid uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal --title="Workspace name" -e "$self" prompt "$id" ;;
  prompt)
    id="${2:-}"
    current="$(jq -r --arg id "$id" '.[$id] // ""' "$names" 2>/dev/null)"
    name="$(gum input --header "工作區 $id 的名稱（留空＝改回數字）" --value "$current" --char-limit 40)" || exit 0
    write_name "$id" "$name" ;;
  *)
    echo "Usage: workspace-name.sh ask | set <id> <name>" >&2; exit 1 ;;
esac
