# Fork a session from the sessions list

Asked for 2026-12-11: "copy a conversation's context from the list and open a
new one to talk in, sometimes".

## What it does

- Ctrl + K, then F, on a session in the list (open, without a window, at rest
  or closed): a row for the new session appears at the foot, named after the
  first with ` ⑂` at the end, and the line takes the first thing to say to it.
- Enter with words starts it in tmux with no window, as Ctrl + N does, and
  asks it that at once. Enter with nothing opens a terminal window on it.
- The new session begins with all of the first one's conversation (Claude
  Code's own `--resume <id> --fork-session`) and has an id and record of its
  own. The first is not touched and can be gone on with.
- Esc, Ctrl + W or F again on the row takes it back, nothing started.

## How

- `helper/sessions fork <id> <cwd> <name> [text]` starts it through `bin/ct`,
  in the folder the first was started in (a session is found again by folder).
- The name is kept by session id, which is only known once Claude Code has
  made the record of the new process: the helper waits for it (up to 20 s)
  and never names the id forked from.
- The list leaves out a session a later one was forked from, since a session
  sent to the background goes on as a fork and the two look alike. One forked
  from by hand is noted in `~/.local/state/omarchy-setup/branched.json` and
  stays in the list.
- Whether a folder is trusted is answered by the helper only for the home
  folder, as before; elsewhere a window is opened to answer in.

## Checked

- A throwaway session forked through the helper: the fork answered, carried
  the name, and the first stayed in the list; with `branched.json` emptied
  the first was left out, which is what the note is for.
- Claude Code 2.1.337 writes `derived-from … via: fork` in the fork's record
  and gives the new id in `~/.claude/sessions/<pid>.json` from the start.
- `qmllint` on Main and SessionsPanel; `node --test plugins/jeffby8.window-titles/tests/`.

## Note

The code went in with two commits of other sessions at work in the repo at
the same time (`5ae5e35` the helper, `6178bd2` the panel and service).
