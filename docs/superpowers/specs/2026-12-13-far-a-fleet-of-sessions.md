# far: Claude Code sessions on every machine, run from one

Approved by Jeff 2026-12-13 ("一次幹完"), after `far` first sent a task to p645 and p238 and read
the answers back.

## Why it exists

Jeff's limit is how many Claude Code sessions he can run and keep an eye on, not how many machines
or accounts he has. One machine overheats at a handful of sessions; the others sit idle. `far`
makes every machine a place a session can run, from whichever machine he is sitting at.

## What it stands on (nothing new underneath)

- A session is one started by `bin/ct`: Claude Code in tmux (`tmux -L claude`) with no window. It
  shows in that machine's own sessions list (Super + U) and goes on when the sender is off.
- Reached over ssh by the names in `~/.ssh/config` (Tailscale). `here` is this machine, no ssh.
- An answer is read from the record Claude Code keeps (`~/.claude/projects/*/<id>.jsonl`); at work
  or waiting is read from the mark Claude Code puts ahead of the pane's title.
- Accounts are Omarchy's (`omarchy-agent-account-*`): `far` only reports them.

## The ten goals, and what this spec covers

| # | Goal | Here |
|---|---|---|
| 1 | Send a task to another machine | done before this spec |
| 2 | One sessions list (Super + U) over every machine | `far fleet`, read by `helper/sessions list`: see "One list" below |
| 3 | From the phone | **not here**: see "Phone" below |
| 4 | The machine is chosen for you | `far auto <task>` |
| 5 | Accounts: which machine is on which, and how used | shown by `far`; switching stays Omarchy's |
| 6 | A task in a project | `-C <project>`: cloned there if missing, pulled if clean |
| 7 | A queue for the night | `far queue add|run`, `far report` |
| 8 | Something to click when done | **not here**: belongs to what the session is asked, and to CloudPipe |
| 9 | A new machine joins with one command | `enlist.sh` |
| 10 | Told when one is done, waiting on a yes, or a machine is gone | `far watch` (a timer, desktop notifications) |

## Commands

    far                               every machine: memory free, load, temperature, account, sessions
    far <machine> <task>              start a session there; prints its name
    far auto <task>                   the same, on the machine with the most room
    far -w ...                        then wait for the answer and print it
    far -C <project> ...              in ~/Projects/<project> there (Owner/name is cloned if missing)
    far <machine> read|screen|end <name>
    far <machine> say <name> <text>
    far queue add [-C <project>] <task> | far queue | far queue clear
    far queue run [--bg]              sends each to a machine with room, waits for all, writes the report
    far report [hours]                what was sent in the last hours (24) and what each answered
    far watch [install|remove]        one look over the machines; install runs it every minute

## One list

The sessions list shows the other machines' sessions under this machine's own that have no window.

- `bin/far-kept` is handed to bash on each machine over ssh (nothing of this repo is needed there) and
  prints its tmux-kept sessions as JSON: id, tmux name, pane title, status, folder, title, what was last
  asked, what was last answered. `far fleet` runs it on every machine at once and keeps the result in
  `~/.local/state/omarchy-setup/far/fleet.json`. Measured: 0.3 s for two machines, over one ssh
  connection per machine that is kept open for two minutes (ControlMaster).
- `helper/sessions list` adds what that file holds to `closed`, as alive, each with `machine` and a tmux
  name of the form `<name>@<machine>`. It starts `far fleet` behind itself when the file is more than
  3 s old, and leaves the file out when it is more than 90 s old. The list is read every 1 to 3 s while
  it is up, so the other machines are a few seconds behind.
- `send`, `live`, `end` and `resume` take such a name and go through `far`: say, the screen, end, and a
  terminal window here attached over ssh. So the panel's own code is the same for both; only the line
  under the name differs (the machine, then the folder there).
- `sessions new` with a text beginning `@<machine>` or `@auto` starts it with `far`.
- Not there: forking one on another machine (its conversation is not on this disk), and putting one to
  rest.

Tested through the helper, not by hand in the panel: started on p645 with `@p645`, answered `5`, said
something more, answered `15`, attached over ssh, ended, gone from the list.

## Choosing a machine

Room on a machine is the smaller of: (memory free in MB − 1000) / 400, and cores − sessions at
work; none above 85°C. 400 MB is what a session was measured to hold on this machine (375 MB),
1000 MB is left for the machine itself. The machine with the most room is taken, the lower load
on a tie. With no room anywhere `far auto` says so; the queue waits.

## Kept on this machine, not in the repo

`~/.config/omarchy-setup/far-machines` (the machines, one to a line), and under
`~/.local/state/omarchy-setup/far/`: `runs.tsv` (what was sent), `answers/` (answers as they came),
`queue/`, `watch.tsv`, reports.

## Trust

A session started in a folder Claude Code has not seen asks whether the folder is trusted, and
with no window nobody can answer. `far` answers yes, for the home folder (Jeff's say, 2026-12-10)
and for a project he names with `-C`: naming it is the say.

## Phone

Not built, and not to be built on ClaudeBot first. Looked up 2026-12-13 (code.claude.com/docs:
remote-control, cross-session-messaging, agent-view, headless): Claude Code's own Remote Control
puts a session on claude.ai and the phone app (`remoteControlAtStartup: true` in user settings
turns it on for every session), so sessions `far` starts can be reached from the phone once that
is on. Not confirmed: that the phone shows all the machines' sessions in one list.

What Claude Code does not have, and `far` is for: starting a session on a named machine from a
terminal (`claude --bg` and `claude agents` are one machine only), and one list over every
machine. Of the tools found (claude-squad, CCManager, Happy), none sends to other machines over
ssh; Happy is the nearest for the phone, through a relay server of its own.

## Found while building

- ssh takes what a loop around it is reading: a look over a machine is given nothing to read.
- A short task is over between two looks, so "at work, then waiting" misses it: a session sent
  from here is also told of the first time it is seen waiting.
- An empty field between tabs is not read back as a field: no project is kept as a dash.
- The queue sends to the machine with the most room each time, so short tasks all land on the
  roomiest machine; they spread only once it fills.

## Not tested

`enlist.sh` on a machine fresh from the installer: only its `--check` was run, on a machine
already set up.
