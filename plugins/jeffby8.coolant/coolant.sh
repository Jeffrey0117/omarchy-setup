#!/bin/bash
# Deals with what the Coolant bar light is on about.
#   coolant.sh ask      a small terminal says what it is and what to do; Enter agrees
#   coolant.sh status   prints the current alert
runtime="${XDG_RUNTIME_DIR:-/tmp}/coolant"
alert="$runtime/alert.json"
self="$(readlink -f "$0")"

snooze() {
  local key="$1" minutes="$2" until now
  now="$(date +%s)"
  until=$((now + minutes * 60))
  [[ -s $runtime/snooze.json ]] || echo '{}' > "$runtime/snooze.json"
  jq --arg key "$key" --argjson until "$until" --argjson now "$now" \
    'with_entries(select(.value > $now)) | .[$key] = $until' "$runtime/snooze.json" > "$runtime/snooze.json.tmp" \
    && mv "$runtime/snooze.json.tmp" "$runtime/snooze.json"
}

case "${1:-}" in
  status)
    [[ -s $alert ]] && jq . "$alert" || echo '{"level":"ok"}' ;;
  ask)
    exec setsid uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal --title="Coolant" -e "$self" prompt ;;
  prompt)
    level="$(jq -r '.level // "ok"' "$alert" 2>/dev/null)"
    if [[ $level == ok || -z $level ]]; then
      gum style --padding "1 2" "現在沒有需要處理的事。CPU $(jq -r '.temp // "?"' "$alert" 2>/dev/null)°C"
      sleep 1.5
      exit 0
    fi
    IFS=$'\t' read -r temp reason action label pid name key minutes < <(jq -r '[.temp, .reason, .action, .label, .pid, .name, .key, .snoozeMinutes] | @tsv' "$alert")
    gum style --border rounded --padding "1 2" --margin "1 1" "CPU ${temp}°C" "" "$reason" "" "建議：$label"
    if [[ $action == none ]]; then
      gum confirm --affirmative "知道了" --negative "" "這段時間先不提醒" || true
      snooze "$key" "$minutes"
      exit 0
    fi
    if gum confirm --default=yes --affirmative "同意 (Enter)" --negative "不用 (Esc)" "要照做嗎？"; then
      case "$action" in
        kill)
          # Only the program the alert named, and only if it is still that one.
          if [[ $pid =~ ^[0-9]+$ && "$(ps -o comm= -p "$pid" 2>/dev/null)" == "$name" ]]; then
            kill "$pid" && echo "已結束 $name ($pid)"
          else
            echo "$name 已經不在了"
          fi ;;
        powersave)
          powerprofilesctl set power-saver && echo "已切到省電模式。要切回來：powerprofilesctl set balanced" ;;
      esac
      sleep 1.2
    fi
    snooze "$key" "$minutes" ;;
  *)
    echo "Usage: coolant.sh ask | status" >&2; exit 1 ;;
esac
