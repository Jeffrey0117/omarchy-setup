#!/bin/bash
# Deals with what the Coolant bar light is on about.
#   coolant.sh ask      a small terminal says what it is and what to do; Enter agrees.
#                       With nothing to deal with, it is a page about the machine.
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

first() { head -n1 "$1" 2>/dev/null; }

# With nothing to deal with, the page is about the machine instead: what it
# is, how it is doing now, today's hottest, and the shortcuts this repo adds.
about() {
  local dmi=/sys/class/dmi/id bat temp peak
  bat="$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1)"
  temp="$(jq -r '.temp // "?"' "$alert" 2>/dev/null)"
  peak="$(jq -r 'select(.max != null) | "\(.max)°C（\(.maxAt)），變紅 \(.alerts) 次"' "$runtime/today.json" 2>/dev/null)"

  {
    echo "這台電腦"
    echo "  機型    $(first $dmi/sys_vendor) $(first $dmi/product_name)"
    echo "  處理器  $(lscpu | sed -n 's/^Model name: *//p' | head -n1)，$(nproc) 執行緒"
    echo "  顯示卡  $(lspci 2>/dev/null | sed -n 's/.*\(VGA\|3D\|Display\)[^:]*: *//p' | head -n1 | cut -c1-60)"
    echo "  記憶體  $(free -m | awk '/^Mem:/ {printf "%.1f GB，已用 %.1f GB", $2/1024, $3/1024}')"
    echo "  硬碟    $(df -h / | awk 'NR==2 {print $2 "，已用 " $3 " (" $5 ")"}')"
    echo "  螢幕    $(hyprctl -j monitors 2>/dev/null | jq -r '[.[] | "\(.width)x\(.height)@\(.refreshRate | round)Hz"] | join("、")')"
    if [[ -n $bat ]]; then
      echo "  電池    $(first "$bat/capacity")%，$(first "$bat/status")$(awk -v f="$(first "$bat/energy_full")" -v d="$(first "$bat/energy_full_design")" 'BEGIN { if (d > 0) printf "，健康度 %d%%", f / d * 100 }')"
    fi
    echo "  系統    Omarchy $(omarchy version 2>/dev/null | head -n1)，Linux $(uname -r)"
    echo
    echo "現在"
    echo "  溫度    ${temp}°C　今天最高 ${peak:-還沒有紀錄}"
    echo "  負載    $(cut -d' ' -f1-3 /proc/loadavg)　開機 $(uptime -p | sed 's/^up //')"
    echo "  電源    $(powerprofilesctl get 2>/dev/null)"
    echo "  最忙    $(top -b -n 2 -d 0.4 -o %CPU -w 200 | awk '/^top -/ {n++} n == 2 && /^ *[0-9]/ {printf "%s %s%%　", $12, $9; if (++c == 4) exit}')"
    echo "  記憶體大戶（約）  $(ps -eo rss=,comm= --sort=-rss | awk '{sum[$2] += $1} END {for (name in sum) printf "%d %s\n", sum[name] / 1024, name}' | sort -rn | head -n4 | awk '{printf "%s %dMB　", $2, $1}')"
  } | gum style --border rounded --padding "0 2" --margin "0 1"

  # The shortcuts come from the hypr modules beside this plugin in the repo.
  local modules
  modules="$(dirname "$self")/../../hypr"
  if compgen -G "$modules/*.lua" >/dev/null; then
    {
      echo "這套設定加的快捷鍵"
      sed -n 's/^ *o\.bind("\([^"]*\)", *"\([^"]*\)".*/\1\t\2/p' "$modules"/*.lua \
        | awk -F'\t' '{gsub(/SUPER/, "Super", $1); gsub(/SHIFT/, "Shift", $1); gsub(/ALT/, "Alt", $1); gsub(/CTRL/, "Ctrl", $1); printf "  %-28s %s\n", $1, $2}'
    } | gum style --border rounded --padding "0 2" --margin "0 1"
  fi
}

case "${1:-}" in
  status)
    [[ -s $alert ]] && jq . "$alert" || echo '{"level":"ok"}' ;;
  ask)
    exec setsid uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal --title="Coolant" -e "$self" prompt ;;
  prompt)
    level="$(jq -r '.level // "ok"' "$alert" 2>/dev/null)"
    if [[ $level == ok || -z $level ]]; then
      about
      read -rsn1 -p "  按任意鍵關閉"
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
