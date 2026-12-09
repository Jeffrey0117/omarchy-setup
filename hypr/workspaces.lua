-- Workspace names: the bar shows a name beside the workspace in use (the
-- jeffby8.workspaces shell plugin). Super + N asks for that workspace's name;
-- left empty, the workspace goes by its number again.
o.bind("SUPER + N", "為工作區命名", os.getenv("HOME") .. "/.config/omarchy/plugins/jeffby8.workspaces/workspace-name.sh ask")
