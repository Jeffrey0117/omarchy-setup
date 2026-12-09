# Starts Claude Code in the app-agents slice (see systemd/app-agents.slice), so
# its work yields to whatever is being used. Sourced from ~/.bashrc.
# `command claude` runs it the ordinary way.
claude() {
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && command -v systemd-run >/dev/null; then
    systemd-run --user --scope --quiet --collect --slice=app-agents.slice -- claude "$@"
  else
    command claude "$@"
  fi
}
