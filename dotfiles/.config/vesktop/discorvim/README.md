# DiscorVim

Our own copy of [vimcord](https://github.com/RyanAHayden/vimcord) by RyanAHayden, changed a lot since.

Vim-style Discord, as a [Vencord](https://github.com/Vendicated/Vencord) userplugin: lazygit-style panes, a message
cursor you move with `j`/`k`, NORMAL / INSERT / VISUAL modes, which-key hints and a Space
leader. Colors follow Discord's (or your Vencord theme's).

Press `?` in Discord for every binding, or `/` after any prefix to search them.

## Install

Run `scripts/setup-discorvim.sh` from the dotfiles repo: it builds Vencord from source with DiscorVim in it. Then enable
**DiscorVim** in Vencord's plugin settings and restart Vesktop. Run it again after editing anything here.

## Modes

- **NORMAL**: DiscorVim has the keyboard. The message cursor is always on screen.
- **INSERT**: typing in a text box (`i`, `r` get you there). `Esc` always goes back to NORMAL, keeping your draft.
- **VISUAL**: `v` selects messages; move to extend, then `y` copies them or `Ctrl-d` deletes them (asks once).
- In NORMAL, each `Esc` backs out of one thing: keys typed so far, visual mode, a list pane, a pending reply, then marks the channel read.
- `Alt-z`, in NORMAL or INSERT, starts the message over: it clears the text, the reply and any attachments.

## Keys

| Panes | |
|---|---|
| `1` `2` `3` `4` | focus servers, channels, messages (or friends), members (or a DM's profile, or Active Now) |
| `Tab` / `Shift-Tab` | next / previous pane (wraps around) |
| `h` / `l` | pane to the left / right |
| `Enter` | open the highlighted server, channel, member or friend |
| `/` | in the channels or servers pane: fuzzy-find in it (servers start with the most recently used) |
| `/` | in the messages pane: search this channel; Page Up / Page Down changes results page |
| `Space e` / `Space m` | hide / show channels, members |
| `Space u` | UI toggles: `s` servers, `h` channel header |
| `Space z` | zoom: only the chat and header (`Space u h` hides the header too) |

In an open profile, `j`/`k`/`h`/`l` move over its buttons, links and servers (`Enter` clicks), `Ctrl-h`/`Ctrl-l` jump
between its two columns, `d`/`u` scroll, `Tab` works as in
Discord, `H`/`L` switch its tabs, `i` goes to its message box and `q` closes it. In
Discord's menus (right-click, or a card's menu in Active Now), `j`/`k`/`h`/`l` move and `q` closes. In any other
popup (settings, a plugin's options) and the `?` sheet, `j`/`k` and `d`/`u` scroll.

A hidden pane shows while it's focused, and a hidden channel or member list (or DM profile) comes out when the mouse
goes to its edge of the window. The channel and member lists (and a DM's profile) hide on their own in a narrow
window. GIFs in the message under the cursor play as if hovered. On the Friends page, pane 3 is the friends list: `j`/`k` move, `Enter` opens the DM, and pane 4 is the Active Now cards: `Enter` opens a card's menu (message, join voice, profiles).

| Moving | |
|---|---|
| `j` / `k` | down / up (messages, or the focused list) |
| `gg` / `G` | top / bottom |
| `d` `u` | half page down / up |
| `gd` | go to the message this one replies to |

| On the message under the cursor | |
|---|---|
| `r` / `R` | reply / reply without ping |
| `e` | edit (yours) |
| `Ctrl-d` | delete (asks first) |
| `yy` `yl` `yi` | copy text, link, ID |
| `+` | react |
| `p` `f` `t` `Ctrl-u` | pin, forward, open/start thread, mark unread |
| `gu` | open the author's profile (in a list: the member, friend or DM's profile) |
| `Enter` | play its video or voice message (again to pause), open its PDF in your PDF app, or else open its first link |

| Going places | |
|---|---|
| `J` / `K` | next / previous channel (in the servers pane: server) |
| `gi` | first unread message |
| `Space Space` | quick switcher (`Ctrl-j`/`k` to move, `Enter` opens, `Esc` closes). Discord's own `Ctrl-k` for it is off |
| `/` / `Space s g` | search this channel / everywhere |

| Voice | |
|---|---|
| `c` / `C` | call the open DM or group DM / join its call without ringing anyone |
| `Space v m` / `Space v d` | mute / deafen |
| `Space v s` | share screen / stop |
| `Space v c` | camera |
| `Space v v` / `Space v x` | go to your voice channel / disconnect |

Plus `Space p` pins, `Space i` inbox (mentions, unreads, notifications), `Space a` attach a file, `Space r` mark server read.

## The look

Names in the chat and the member list get a color per person, like IRC: yours keeps one blue, everyone else gets
the theme's green, yellow or purple.

The window's own buttons are hidden (a setting brings them back).

## Settings

Hiding channels/servers/header, the auto-hide width, scrolloff, the which-key delay, whether
stray letters are ignored in NORMAL, and whether `Esc` leaves text boxes. Discord's own keyboard mode (Tab hopping
between buttons, with focus outlines) is always switched off: Tab cycles DiscorVim's panes instead.

## How it works

Only the name colors patch Discord's code (two patches, from Vencord's IrcColors). For the rest, DiscorVim listens for
keys before Discord does, and calls Discord's own keybind actions and message helpers (found by what they do, so a
Discord update breaks one action at a time, with a toast, rather than the plugin). The message cursor and highlights
are data attributes on Discord's elements.

## License

GPL-3.0-or-later, like Vencord.
