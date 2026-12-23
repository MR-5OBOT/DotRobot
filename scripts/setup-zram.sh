#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

# zram swap at half of RAM, at most 8 GiB (packages/arch/zram-generator.conf),
# plus the swap settings that suit compressed swap (packages/arch/99-zram.conf),
# with zswap switched off (packages/arch/zswap-off.conf).
# A running zram device keeps its old size until the next boot.
main() {
  require_arch
  pacman_install zram-generator
  sudo install -Dm 644 "${PACKAGES_DIR}/zram-generator.conf" /etc/systemd/zram-generator.conf
  sudo install -Dm 644 "${PACKAGES_DIR}/99-zram.conf" /etc/sysctl.d/99-zram.conf
  sudo systemctl daemon-reload
  # Fails after a kernel upgrade: the running kernel's modules are gone until a reboot.
  sudo systemctl start dev-zram0.swap || warn "zram can't start yet; it turns on at the next boot"
  sudo sysctl -q -p /etc/sysctl.d/99-zram.conf
  sudo install -Dm 644 "${PACKAGES_DIR}/zswap-off.conf" /etc/tmpfiles.d/zswap-off.conf
  sudo systemd-tmpfiles --create /etc/tmpfiles.d/zswap-off.conf
  log "zram swap: $(swapon --show=NAME,SIZE --noheadings | grep zram || echo 'starts at next boot')"
}

main "$@"
