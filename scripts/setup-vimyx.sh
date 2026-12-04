#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

# keymaps.lua and shell.qml load vimyx from this exact path.
readonly VIMYX_DIR="${HOME}/repos/vimyx"

main() {
  require_arch
  pacman_install base-devel git wayland

  # The repo is private, so this needs the SSH key from setup-git-ssh.sh. Warn
  # instead of failing: the desktop works without vimyx and install.sh must go on.
  if [[ ! -d "${VIMYX_DIR}" ]] && ! git clone git@github.com:MR-5OBOT/vimyx.git "${VIMYX_DIR}"; then
    warn "Could not clone vimyx; run scripts/setup-git-ssh.sh, then this script again."
    return 0
  fi

  make -C "${VIMYX_DIR}"
  symlink_path "${VIMYX_DIR}/vimyx" "${HOME}/.local/bin/vimyx"
  log "vimyx is ready: Super+Space from the next login"
}

main "$@"
