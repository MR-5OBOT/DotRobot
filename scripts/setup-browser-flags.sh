#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

readonly FLAGS_FILE="${ASSETS_DIR}/presets/browser-flags/chromium-hwaccel.conf"
readonly HELIUM_FLAGS_FILE="${ASSETS_DIR}/presets/browser-flags/helium-brovim.conf"
readonly LAUNCHER_DIR="${LAUNCHER_DIR:-/usr/bin}"

# Chromium-based packages (chromium, chrome, brave, brave-origin, helium, edge, ...)
# install a wrapper script that reads "<name>-flags.conf" from $XDG_CONFIG_HOME;
# vivaldi's is "vivaldi-*.conf". Find them by scanning the wrappers instead of
# keeping a list, so a new browser or a renamed package (brave-origin) is picked
# up. Prints "command:flags file", one per flags file. -I skips real binaries,
# which never read one.
find_launchers() {
  local path conf

  while IFS= read -r path; do
    { grep -IoE -- '[[:alnum:]._-]+-flags\.conf|vivaldi[[:alnum:]-]*\.conf' "${path}" || true; } | sort -u |
      while IFS= read -r conf; do printf '%s:%s\n' "${path##*/}" "${conf}"; done
  done < <(grep -IlE -- '-flags\.conf|vivaldi[[:alnum:]-]*\.conf' "${LAUNCHER_DIR}"/* 2>/dev/null) |
    sort -t: -k2,2 -u
}

# Keep the original flags backup and at most one newer replacement.
keep_existing() {
  local target="$1"
  local source="$2"
  local backup="${target}.bak"

  if [[ -L "${target}" && "$(readlink "${target}")" == "${source}" ]]; then
    return 0
  fi
  if [[ -e "${target}" || -L "${target}" ]]; then
    if [[ -e "${backup}" || -L "${backup}" ]]; then
      backup="${backup}.latest"
      mv -T -- "${target}" "${backup}"
    else
      mv -T --update=none-fail -- "${target}" "${backup}"
    fi
    warn "Moved your existing ${target} to ${backup}"
  fi
}

main() {
  local config_home="${XDG_CONFIG_HOME:-${HOME}/.config}"
  local entry answer i flags_file
  local -a found=()

  [[ -f "${FLAGS_FILE}" ]] || die "Missing ${FLAGS_FILE}"
  [[ -f "${HELIUM_FLAGS_FILE}" ]] || die "Missing ${HELIUM_FLAGS_FILE}"
  if ! command -v vainfo >/dev/null 2>&1; then
    log "vainfo (libva-utils) is not installed; skipped the VA-API driver check"
  elif ! vainfo 2>/dev/null | grep -q VAEntrypointVLD; then
    warn "vainfo reports no VA-API decode profiles; install your GPU's VA-API driver or the flags have nothing to use"
  fi

  mapfile -t found < <(find_launchers)
  if ((${#found[@]} == 0)); then
    log "No installed browser reads a flags file; nothing to link"
    return 0
  fi

  printf 'Browsers that read a flags file:\n'
  for i in "${!found[@]}"; do
    printf '  %d) %s -> %s/%s\n' "$((i + 1))" "${found[i]%%:*}" "${config_home}" "${found[i]#*:}"
  done
  printf 'Helium also enables Brovim on browser pages.\n'
  printf 'Link browser flags for [numbers, a = all, Enter = none]: '
  read -r answer

  if [[ -z "${answer}" ]]; then
    log "Skipped browser flags"
    return 0
  fi
  if [[ "${answer}" == "a" ]]; then
    answer="$(seq -s ' ' 1 "${#found[@]}")"
  fi

  for i in ${answer//,/ }; do
    if ! [[ "${i}" =~ ^[0-9]+$ ]] || ((i < 1 || i > ${#found[@]})); then
      warn "Ignoring '${i}'"
      continue
    fi
    entry="${found[i - 1]}"
    flags_file="${FLAGS_FILE}"
    if [[ "${entry#*:}" == "helium-browser-flags.conf" ]]; then
      flags_file="${HELIUM_FLAGS_FILE}"
    fi
    keep_existing "${config_home}/${entry#*:}" "${flags_file}"
    symlink_path "${flags_file}" "${config_home}/${entry#*:}"
  done
  log "Restart each linked browser, then check chrome://media-internals (video_decoder) while a video plays"
}

main "$@"
