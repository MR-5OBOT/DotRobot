#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

# Bluetooth USB power saving off: some chips freeze after autosuspend, which drops
# Bluetooth audio. Takes effect at the next boot.
# Undo: sudo rm /etc/modprobe.d/btusb.conf, then reboot.
main() {
  require_arch
  echo 'options btusb enable_autosuspend=n' | sudo tee /etc/modprobe.d/btusb.conf >/dev/null
  log "Bluetooth power saving off after the next reboot"
}

main "$@"
