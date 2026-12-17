#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

readonly BRAVE_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/BraveSoftware"

# Helium's hand-made shortcut list, copied: every Brave command loses its keys
# except these (command id -> keys). Alt+L address bar, Alt+Tab next pane and
# Alt+Z are Helium's own; the rest are the Chromium basics Helium kept
# (bookmark, save, open file, devtools, stop, help). Brave re-adds tap-Alt
# (focus the menu, 39003) on every start, so it stays listed.
readonly SHORTCUTS='{
  "39001": ["Alt+KeyL"], "39003": ["Alt"], "39004": ["Alt+Tab"], "39009": ["Alt+KeyZ"],
  "35000": ["Control+KeyD"], "35004": ["Control+KeyS"], "40000": ["Control+KeyO"],
  "40004": ["Control+Shift+KeyI"], "37003": ["Escape"], "40019": ["F1"]
}'
# brave://flags: Workspaces "Enabled", Focus Mode "Enabled - No URL display".
readonly FLAGS='["brave-workspace@1", "brave-focus-mode@4"]'

# Brave rewrites both files when it quits, so an edit made while it runs is lost.
# SingletonLock points at "<host>-<pid>" while that Brave is open.
is_running() {
  local lock
  lock="$(readlink "$1/SingletonLock" 2>/dev/null)" || return 1
  kill -0 "${lock##*-}" 2>/dev/null
}

# Writes through a temp file and keeps the first original as <file>.bak.
edit_json() {
  local file="$1"
  shift
  [[ -e "${file}.bak" ]] || cp "${file}" "${file}.bak"
  jq -c "$@" "${file}" >"${file}.tmp"
  mv "${file}.tmp" "${file}"
}

# shortcut: only the Default profile, extra Brave profiles need their own run.
apply() {
  local dir="$1"
  local prefs="${dir}/Default/Preferences"
  local state="${dir}/Local State"

  if is_running "${dir}"; then
    warn "Close ${dir##*/} first; skipped it"
    return 0
  fi
  # Without default_accelerators Brave treats every default key as new and adds it back.
  if ! jq -e '.brave.accelerators and .brave.default_accelerators' "${prefs}" >/dev/null; then
    warn "Open and close ${dir##*/} once first; skipped it"
    return 0
  fi

  edit_json "${prefs}" --argjson keep "${SHORTCUTS}" '.brave.accelerators |= (map_values([]) + $keep)'
  edit_json "${state}" --argjson flags "${FLAGS}" '
    ($flags | map(sub("@.*"; ""))) as $names
    | .browser.enabled_labs_experiments =
        ([(.browser.enabled_labs_experiments // [])[] | select(sub("@.*"; "") | IN($names[]) | not)] + $flags)'
  log "Set Helium shortcuts and flags in ${dir##*/}"
}

main() {
  local answer i dir
  local -a found=()

  command -v jq >/dev/null 2>&1 || die "jq is not installed"
  for dir in "${BRAVE_DIR}"/*/; do
    dir="${dir%/}"
    [[ -f "${dir}/Default/Preferences" && -f "${dir}/Local State" ]] && found+=("${dir}")
  done
  if ((${#found[@]} == 0)); then
    log "No Brave profile found; open Brave once, close it, then run this again"
    return 0
  fi

  printf 'Brave versions with a profile:\n'
  for i in "${!found[@]}"; do
    printf '  %d) %s (%s)\n' "$((i + 1))" "${found[i]##*/}" "$(cat "${found[i]}/Last Version" 2>/dev/null || echo '?')"
  done
  printf 'Apply Helium shortcuts + flags to [numbers, a = all, Enter = none]: '
  read -r answer

  if [[ -z "${answer}" ]]; then
    log "Skipped Brave setup"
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
    apply "${found[i - 1]}"
  done
}

main "$@"
