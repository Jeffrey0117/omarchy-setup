#!/bin/bash
# Puts this repo's Omarchy customizations in place on this machine: links each
# plugin into ~/.config/omarchy/plugins, builds what needs building, enables
# the plugins, and installs shell.json (the bar layout) if there is none yet.
# Safe to run again after a pull.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
config="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
mkdir -p "$config/plugins"

for tool in gcc wayland-scanner pkg-config; do
  command -v "$tool" >/dev/null || { echo "missing $tool: sudo pacman -S --needed base-devel wayland" >&2; exit 1; }
done

for plugin in "$repo"/plugins/*/; do
  id="$(basename "$plugin")"
  target="$config/plugins/$id"
  if [[ -e $target && ! -L $target ]]; then
    backup="$target.backup-$(date +%Y%m%d-%H%M%S)"
    echo "$id: keeping the existing folder as $backup"
    mv "$target" "$backup"
  fi
  ln -sfn "${plugin%/}" "$target"
  [[ -x $plugin/helper/build.sh ]] && "$plugin/helper/build.sh"
  omarchy plugin validate "${plugin%/}"
  omarchy plugin enable "$id" || echo "$id: enable it by hand with: omarchy plugin enable $id"
done

if [[ ! -e $config/shell.json ]]; then
  cp "$repo/shell.json" "$config/shell.json"
  echo "installed shell.json"
elif ! cmp -s "$repo/shell.json" "$config/shell.json"; then
  echo "shell.json here differs from the repo's; left alone. To take the repo's: cp '$repo/shell.json' '$config/shell.json'"
fi

echo "done"
