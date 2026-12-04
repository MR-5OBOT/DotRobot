#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

readonly VIMYX_DIR="${DOTFILES_DIR}/.config/vimyx"

main() {
  require_arch
  pacman_install base-devel wayland

  make -C "${VIMYX_DIR}"
  symlink_path "${VIMYX_DIR}/vimyx" "${HOME}/.local/bin/vimyx"
  log "vimyx is ready: Super+Space from the next login"
}

main "$@"
