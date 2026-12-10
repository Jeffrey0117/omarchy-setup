#!/bin/bash
# Deals with what the Coolant bar light is on about.
#   coolant.sh ask      a small terminal says what it is and what to do; Enter agrees.
#                       With nothing to deal with, the card on the bar opens instead.
#   coolant.sh act      does what the alert proposes, without asking (the card's button)
#   coolant.sh dismiss  leaves it, and keeps quiet about it for a while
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

# Does what the alert proposes: only to the program it named, and only if
# that is still the same program.
act() {
  local action pid name
  IFS=$'\t' read -r action pid name < <(jq -r '[.action, .pid, .name] | @tsv' "$alert")
  case "$action" in
    kill)
      if [[ $pid =~ ^[0-9]+$ && "$(ps -o comm= -p "$pid" 2>/dev/null)" == "$name" ]]; then
        kill "$pid" && echo "已結束 $name ($pid)"
      else
        echo "$name 已經不在了"
      fi ;;
    powersave)
      powerprofilesctl set power-saver && echo "已切到省電模式。要切回來：powerprofilesctl set balanced" ;;
  esac
}

snooze_alert() {
  local key minutes
  IFS=$'\t' read -r key minutes < <(jq -r '[.key, .snoozeMinutes] | @tsv' "$alert")
  [[ -n $key && $key != null ]] && snooze "$key" "${minutes:-15}"
}

case "${1:-}" in
  status)
    [[ -s $alert ]] && jq . "$alert" || echo '{"level":"ok"}' ;;
  ask)
    # Something to deal with: a small terminal, where Enter agrees. Nothing:
    # the card under the bar's temperature, which is about the machine.
    if [[ "$(jq -r '.level // "ok"' "$alert" 2>/dev/null)" == ok ]]; then
      exec omarchy-shell coolant toggle
    fi
    exec setsid uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal --title="Coolant" -e "$self" prompt ;;
  act)
    [[ "$(jq -r '.level // "ok"' "$alert" 2>/dev/null)" == ok ]] && exit 0
    act
    snooze_alert ;;
  dismiss)
    snooze_alert ;;
  prompt)
    level="$(jq -r '.level // "ok"' "$alert" 2>/dev/null)"
    [[ $level == ok || -z $level ]] && exit 0
    IFS=$'\t' read -r temp reason action label < <(jq -r '[.temp, .reason, .action, .label] | @tsv' "$alert")
    gum style --border rounded --padding "1 2" --margin "1 1" "CPU ${temp}°C" "" "$reason" "" "建議：$label"
    if [[ $action == none ]]; then
      gum confirm --affirmative "知道了" --negative "" "這段時間先不提醒" || true
    elif gum confirm --default=yes --affirmative "同意 (Enter)" --negative "不用 (Esc)" "要照做嗎？"; then
      act
      sleep 1.2
    fi
    snooze_alert ;;
  *)
    echo "Usage: coolant.sh ask | act | dismiss | status" >&2; exit 1 ;;
esac
