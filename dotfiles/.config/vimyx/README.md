# vimyx

Click things on your screen from the keyboard. Press `Super+Space` to label visible targets on
the current screen, then type a label to click it. Detection is based on appearance, so some
clickable things may be missed and some labels may appear on things that are not clickable.

| Keys                   | Action                 |
| ---------------------- | ---------------------- |
| label                  | left click             |
| `Shift` + label        | right click            |
| `Ctrl` + label         | hover                  |
| `2`, then the label    | double click           |
| `Esc` or `Super+Space` | close the labels       |

It can also work inside open menus. From a terminal, run `vimyx` or `vimyx open` to show labels,
`vimyx close` to hide them, or `vimyx --help` for usage.

## Install

vimyx needs Hyprland (with a Lua config), Quickshell, grim, Make, a C compiler, wayland-scanner and the Wayland client headers and library.

1. Link or copy this folder to `~/.config/vimyx` (the files expect that path) and run `make` there.
1. In your Hyprland config, load the hint-mode keys and bind the launcher:
   ```lua
   dofile(os.getenv("HOME") .. "/.config/vimyx/vimyx.lua")
   hl.bind("SUPER + Space", hl.dsp.submap("vimyx"))
   ```
   If upgrading, update the launcher binding so Hyprland captures the first letter immediately.
1. In your Quickshell `shell.qml`, inside `ShellRoot`, load the component that receives CLI requests and draws the overlay:
   `LazyLoader { source: Quickshell.env("HOME") + "/.config/vimyx/Labels.qml"; active: true }`.
1. For the command, run `mkdir -p ~/.local/bin && ln -s ~/.config/vimyx/vimyx ~/.local/bin/vimyx`
   and ensure `~/.local/bin` is in your `PATH`.

## How it works

`detect` looks at a screenshot and finds what looks like a button, icon or text, so apps need no
setup. Quickshell draws the labels, and `click` clicks. Screenshots are never saved.

Changing the focused window, workspace or monitor dismisses the hints. If content moves inside the same window, press Esc and reopen hints for a fresh screenshot.

`make test` checks the detector and CLI. On a configured desktop with a visible target, `make test-session` opens and closes the overlay and checks that the keyboard returns to normal.
