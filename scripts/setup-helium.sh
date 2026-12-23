#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

# Helium's custom shortcuts, saved from a working setup. Each entry is a change
# to Helium's default keys for one command (removed / added).
readonly SHORTCUTS_FILE="${ASSETS_DIR}/presets/browser-shortcuts/helium.json"
readonly HELIUM_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/net.imput.helium"

main() {
  local prefs="${HELIUM_DIR}/Default/Preferences"
  local lock

  command -v jq >/dev/null 2>&1 || die "jq is not installed"
  [[ -f "${SHORTCUTS_FILE}" ]] || die "Missing ${SHORTCUTS_FILE}"
  # Helium rewrites Preferences when it quits, so an edit made while it runs is lost.
  if lock="$(readlink "${HELIUM_DIR}/SingletonLock" 2>/dev/null)" && kill -0 "${lock##*-}" 2>/dev/null; then
    # Not an error, so install.sh (set -e) goes on to its next steps.
    warn "Helium is open; close it, then run scripts/setup-helium.sh"
    return 0
  fi

  if [[ -f "${prefs}" ]]; then
    [[ -e "${prefs}.bak" ]] || cp "${prefs}" "${prefs}.bak"
  else
    # Fresh machine: Helium fills in the rest of the file on its first start.
    mkdir -p "${prefs%/*}"
    printf '{}\n' >"${prefs}"
  fi
  jq -c --slurpfile keys "${SHORTCUTS_FILE}" '.helium.browser.custom_accelerators = $keys[0]' "${prefs}" >"${prefs}.tmp"
  mv "${prefs}.tmp" "${prefs}"
  log "Set Helium shortcuts from ${SHORTCUTS_FILE##*/}"
}

main "$@"
