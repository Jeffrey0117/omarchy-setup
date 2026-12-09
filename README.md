# omarchy-setup

My Omarchy desktop customizations, kept in one place so every machine gets them.

## New machine

```bash
git clone https://github.com/Jeffrey0117/omarchy-setup.git ~/Projects/omarchy-setup
~/Projects/omarchy-setup/install.sh
```

Needs `gcc`, `wayland-scanner` and `pkg-config` (`sudo pacman -S --needed base-devel wayland`).

## What is here

| Path | What |
|---|---|
| `plugins/jeffby8.scroll-arrows/` | Two arrows on the right edge of the focused window; hover one to scroll that window. For a bad touchpad. |
| `plugins/jeffby8.window-titles/` | A small label on the middle of the bottom edge of every window with its title and its place among the workspace's windows ("2/3"), each window in a colour of its own and the focused one filled in. A dot marks a Claude Code session at work. `omarchy-shell window-titles toggle` hides or shows them. |
| `plugins/jeffby8.elsewhen/` | World clock, cloned from Omarchy's Elsewhen and changed. |
| `plugins/jeffby8.keycaps/` | The modifiers, shortcuts and function keys being pressed, as small keycaps at the bottom middle of the screen; ordinary typing is left out. Off until turned on. Reads the keyboard through `showmethekey-cli` (the `showmethekey` package), which asks for the password each time it starts. |
| `hypr/keycaps.lua` | Super + Shift + K turns the keycaps on and off. |
| `shell.json` | Bar layout. Copied, not linked, since the shell rewrites it; `./save.sh` copies the live one back here. |

`install.sh` links each folder under `plugins/` into `~/.config/omarchy/plugins/`, so editing a plugin edits the repo. The shell does not notice edits made through a link, and caches a plugin's QML once loaded: an edit shows after the shell restarts.

## Scroll arrows

- Hover an arrow to scroll; leave it to stop. Faster toward the far end of each arrow.
- Speed, delay and position: the numbers at the top of `src/Arrows.qml`.
- `omarchy-shell scroll-arrows toggle` hides or shows them; `refresh` puts them back if a resize left them behind.
- `scroll-helper` is a small C program that turns a virtual mouse wheel; `helper/build.sh` builds it.
