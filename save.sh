#!/bin/bash
# Copies this machine's shell.json (the bar layout) into the repo, to commit.
# Plugins need no saving: they are links into this repo already.
set -euo pipefail
repo="$(cd "$(dirname "$0")" && pwd)"
cp "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json" "$repo/shell.json"
git -C "$repo" status --short
