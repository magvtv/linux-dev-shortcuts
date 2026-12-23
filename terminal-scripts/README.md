# Terminal scripts

| Script | What it does |
|---|---|
| `shortcuts.sh` | Lists the dev-shortcuts commands available on this machine |
| `termcolor.sh` | Changes the background color, text color and opacity (Ptyxis) |

## Setup

From the root of this repo:

```bash
mkdir -p ~/.local/bin
ln -s "$PWD/terminal-scripts/shortcuts.sh" ~/.local/bin/shortcuts
ln -s "$PWD/terminal-scripts/termcolor.sh" ~/.local/bin/termcolor
```

To show the menu whenever a terminal opens, add this to the end of `~/.bashrc`:

```bash
# Show the dev-shortcuts menu when a terminal opens
if [[ $- == *i* && -t 1 && -z "$DEV_SHORTCUTS_SHOWN" ]] && command -v shortcuts >/dev/null; then
  export DEV_SHORTCUTS_SHOWN=1
  shortcuts
fi
```

To add a command to the menu, add a line to `MENU` in `shortcuts.sh`.
