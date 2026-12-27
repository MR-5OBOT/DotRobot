# DotRobot

Arch Linux dotfiles: Hyprland (Lua config), a Quickshell bar, kitty, zsh and tmux.

## New machine

1. Install Arch with a sudo user and a working network, then `sudo pacman -S git`.
2. Clone the repo and run the installer as your normal user:

   ```sh
   git clone https://github.com/MR-5OBOT/DotRobot.git ~/repos/DotRobot
   cd ~/repos/DotRobot && ./install.sh
   ```

   Every step asks Y/n and can be re-run later. Linking replaces whatever is
   already at each target, including `~/Pictures/wallpapers`, without a backup.
3. Reboot, pick **Hyprland (uwsm-managed)** at the login screen, then press
   Super+/ for the keybinds and Super+W for wallpapers.

To adjust for other hardware, edit the laptop and external monitor (name, scale,
position) in `dotfiles/.config/hypr/lua_configs/monitors.lua` and the keyboard ids in
`dotfiles/keyd/default.conf` (then run `scripts/setup-keyd.sh`).

## By hand

- Claude Code, Codex, and OpenCode: if not installed during `install.sh`, install the official CLIs from `https://claude.ai`, `https://chatgpt.com/codex`, and `https://opencode.ai`, then run `scripts/setup-agents.sh`.
- Discord (Vesktop), once: turn on the `mr5obot-theme.css` theme and the DiscorVim plugin, then in its
  settings turn Hide servers on and Hide header off.

## Extra scripts

The installer doesn't offer these; run them when needed.

- `scripts/setup-wifi-stability.sh`: switches Wi-Fi to iwd and turns off its power saving (fixes short drops).
- `sudo scripts/fix-hotspot.sh`: starts the saved NetworkManager hotspot and opens the firewall for it.
- `sleep-power-drain-fix on`: stops sleep draining the battery on laptops like the Dell Latitude 5450; it skips
  laptops that don't need it. `off` undoes it.
