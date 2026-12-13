#!/bin/bash

# Makes a machine fresh from the Omarchy installer one of mine: GitHub signed
# in, my three repos in ~/Projects, the Claude Code settings in place,
# Tailscale with its SSH on, and Claude Code sessions startable from the other
# machines (bin/far). Run at the machine itself: it asks for the password and
# opens two sign-ins in the browser (GitHub, Tailscale).
#
#   curl / copy this file over, then:   bash enlist.sh [--worker] [--check]
#
#   --worker   a machine nobody sits at: no desktop additions, starts without
#              the desktop from the next boot (back: sudo systemctl set-default
#              graphical.target), and sessions go on with nobody signed in
#   --check    change nothing; say what is in place and what is not
#
# Safe to run again: each step looks first. Not yet run on a fresh machine
# (2026-12-13: only --check, on one already set up).

set -uo pipefail

worker=0
check=0
for argument in "$@"; do
  case $argument in
    --worker) worker=1 ;;
    --check) check=1 ;;
    *) echo "enlist: unknown option $argument" >&2; exit 2 ;;
  esac
done

projects="$HOME/Projects"
done_() { printf '  ✓ %s\n' "$1"; }
todo() { printf '  ✗ %s\n' "$1"; }
# A step: what it is, how to tell it is in place, how to put it there.
step() {
  local what=$1 have=$2 make=$3
  if eval "$have" >/dev/null 2>&1; then done_ "$what"; return 0; fi
  if (( check )); then todo "$what"; return 0; fi
  printf '  … %s\n' "$what"
  eval "$make" || { todo "$what (failed; the rest goes on)"; return 1; }
  done_ "$what"
}

echo "GitHub"
step "gh installed" "command -v gh" "sudo pacman -S --noconfirm --needed github-cli"
step "gh signed in" "gh auth status" "gh auth login -h github.com -p https -w"
step "git uses gh's sign-in" "git config --global --get-regexp 'credential.*github.com.helper' | grep -q gh" "gh auth setup-git"
owner=$(gh api user -q .login 2>/dev/null || true)

echo "Repos in $projects${owner:+ (of $owner)}"
mkdir -p "$projects"
for repo in omarchy-setup myclaudeset claude-private; do
  step "$repo" "test -d '$projects/$repo/.git'" "gh repo clone '$owner/$repo' '$projects/$repo' -- -q"
done
# The name and address my commits carry, taken from the repo's own history.
step "git knows who commits" "git config --global user.email" \
  "git config --global user.name \"\$(git -C '$projects/omarchy-setup' log -1 --format=%an)\" && git config --global user.email \"\$(git -C '$projects/omarchy-setup' log -1 --format=%ae)\""

echo "Claude Code"
step "claude installed" "command -v claude" "omarchy-install-ai-claude"
step "claude signed in (run claude once and sign in, then run this again)" "test -s '$HOME/.claude/.credentials.json'" "false"
# myclaudeset's installer replaces ~/.claude/skills and ~/.claude/hooks with
# links into its repo, and with them what Omarchy and other apps put there:
# those are kept aside and put back, and kept out of the repo's commits.
claude_kit() {
  local kit="$projects/myclaudeset" keep entry name
  keep=$(mktemp -d)
  cp -a "$HOME/.claude/skills" "$HOME/.claude/hooks" "$keep"/ 2>/dev/null
  command -v node >/dev/null || { echo "node is missing" >&2; return 1; }
  bash "$kit/install.sh" >/dev/null || return 1
  for entry in "$keep"/skills/* "$keep"/hooks/*; do
    [[ -e $entry || -L $entry ]] || continue
    name="$(basename "$(dirname "$entry")")/$(basename "$entry")"
    [[ -e $kit/$name || -L $kit/$name ]] && continue
    cp -a "$entry" "$kit/$name"
    grep -qxF "$name" "$kit/.git/info/exclude" 2>/dev/null || echo "$name" >>"$kit/.git/info/exclude"
  done
  rm -rf "$keep"
}
step "Claude Code settings (myclaudeset)" "test \"\$(readlink '$HOME/.claude/rules')\" = '$projects/myclaudeset/rules'" claude_kit
step "memory (claude-private)" "test -e '$HOME/.claude/.claude-private-state.json' -o -e '$HOME/.claude/lowkey-patterns.json'" "node '$HOME/.claude/scripts/claude-private-sync.js' restore"

echo "Tailscale"
step "tailscale installed" "command -v tailscale" "sudo pacman -S --noconfirm --needed tailscale"
step "tailscaled running" "systemctl is-active tailscaled" "sudo systemctl enable --now tailscaled.service"
step "signed in, SSH on (sign in with GitHub, not Gmail)" "tailscale debug prefs 2>/dev/null | grep -q '\"RunSSH\": true' && tailscale status" \
  "sudo tailscale up --ssh --accept-routes --operator='$USER'"

echo "Sessions from the other machines"
mkdir -p "$HOME/.local/bin"
step "tmux and jq" "command -v tmux && command -v jq" "sudo pacman -S --noconfirm --needed tmux jq"
if (( worker )); then
  step "far" "test -L '$HOME/.local/bin/far'" "ln -sfn '$projects/omarchy-setup/bin/far' '$HOME/.local/bin/far'"
  step "sessions go on with nobody signed in" "loginctl show-user '$USER' -p Linger | grep -q yes" "sudo loginctl enable-linger '$USER'"
  step "starts without the desktop" "test \"\$(systemctl get-default)\" = multi-user.target" "sudo systemctl set-default multi-user.target"
else
  step "desktop additions (omarchy-setup/install.sh)" "test -L '$HOME/.local/bin/far' && test -L '$HOME/.config/omarchy/plugins/jeffby8.window-titles'" \
    "omarchy-shell shell rescanPlugins >/dev/null 2>&1; '$projects/omarchy-setup/install.sh' >/dev/null; omarchy-shell shell rescanPlugins >/dev/null 2>&1; '$projects/omarchy-setup/install.sh' | tail -n 4"
fi

echo
name=$(tailscale status --json 2>/dev/null | jq -r '.Self.HostName // empty' 2>/dev/null)
echo "On each of the other machines, to send sessions here:"
echo "  ~/.ssh/config:                         Host <short name> / HostName ${name:-<this machine>} / User $USER"
echo "  ~/.config/omarchy-setup/far-machines:  a line with that short name"
(( worker )) || echo "For the rest of the desktop (bar layout, Fcitx, this screen's sizes): open Claude Code in $projects/omarchy-setup and say: read SETUP.md and set this machine up"
