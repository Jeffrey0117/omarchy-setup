# Makes `claude` start in a tmux session of its own (bin/ct), from a shell and
# from the agent launcher alike. Sourced from ~/.bashrc.
#
# Both go through Omarchy's dispatcher for claude, so that is pointed at ct,
# which runs Claude Code the ordinary way for everything but a plain
# interactive start. Omarchy writes the dispatcher again when an agent is
# installed or removed, and in some updates, so it is looked at on every shell
# start and put back. `CT_PLAIN=1 claude` is the ordinary way, this once; to
# undo it for good, drop this file's line from ~/.bashrc and run
# omarchy-agent-account-dispatch.
_ct="$HOME/Projects/omarchy-setup/bin/ct"
_dispatcher="$HOME/.local/state/omarchy/agent-accounts/bin/claude"
if [[ -x $_ct && -f $_dispatcher ]] && ! grep -qF "$_ct" "$_dispatcher"; then
  printf '#!/bin/bash\nexec %q "$@"\n' "$_ct" >"$_dispatcher.new" \
    && chmod +x "$_dispatcher.new" && mv -f "$_dispatcher.new" "$_dispatcher"
fi
unset _ct _dispatcher
