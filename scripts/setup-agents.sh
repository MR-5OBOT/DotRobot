#!/usr/bin/env bash
set -euo pipefail

# Agent setup (offered by install.sh; also runnable standalone).
# Checks for official Claude Code, Codex, and OpenCode CLIs, waits until you
# install any missing ones and type "done", then links shared AGENTS.md,
# statusline, ponytail config, the propsearch skill, and installs plugins.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}"
CODEX_DIR="${CODEX_HOME:-${HOME}/.codex}"
OPENCODE_CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/opencode"
AGENTS_DOTFILES="${DOTFILES_DIR}/agents"
SETTINGS_FILE="${CLAUDE_DIR}/settings.json"
STATUSLINE_SCRIPT="statusline-command.sh"

refresh_path() {
  local dir
  for dir in "${HOME}/.local/bin" "${HOME}/.opencode/bin"; do
    if [[ -d "${dir}" && ":${PATH}:" != *":${dir}:"* ]]; then
      export PATH="${dir}:${PATH}"
    fi
  done
  hash -r
}

check_clis() {
  local missing reply
  while true; do
    refresh_path
    missing=()
    command -v claude >/dev/null 2>&1 || missing+=("claude   -> https://claude.ai")
    command -v codex >/dev/null 2>&1 || missing+=("codex    -> https://chatgpt.com/codex")
    command -v opencode >/dev/null 2>&1 || missing+=("opencode -> https://opencode.ai")

    (( ${#missing[@]} == 0 )) && return 0

    warn "Install these official CLIs first (in another terminal):"
    printf '  - %s\n' "${missing[@]}"
    printf 'Type "done" when installed to re-check (or "skip" to continue as-is): '
    if ! read -r reply; then
      warn "No input; continuing with installed CLIs only"
      return 0
    fi
    case "${reply,,}" in
      done|d|"")
        log "Re-checking installed CLIs..."
        ;;
      skip|s)
        warn "Skipping missing CLIs; continuing with what is installed"
        return 0
        ;;
      *)
        warn "Type \"done\" to re-check or \"skip\" to continue."
        ;;
    esac
  done
}

# Claude Code writes settings.json itself (model, plugins, theme), so keep it
# a real file and only merge in statusLine.
set_statusline() {
  local script="${CLAUDE_DIR}/${STATUSLINE_SCRIPT}"
  local command tmp

  [[ -e "${AGENTS_DOTFILES}/${STATUSLINE_SCRIPT}" ]] || return 0
  symlink_path "${AGENTS_DOTFILES}/${STATUSLINE_SCRIPT}" "${script}"
  if ! command -v jq >/dev/null 2>&1; then
    warn "jq not found; add statusLine to ${SETTINGS_FILE} by hand"
    return 0
  fi

  printf -v command 'bash %q' "${script}"
  mkdir -p "${CLAUDE_DIR}"
  [[ -s "${SETTINGS_FILE}" ]] || printf '{}\n' > "${SETTINGS_FILE}"
  tmp="$(mktemp "${CLAUDE_DIR}/.settings.json.XXXXXX")"
  if jq --arg cmd "${command}" '.statusLine = {type: "command", command: $cmd}' \
      "${SETTINGS_FILE}" > "${tmp}"; then
    chmod --reference="${SETTINGS_FILE}" "${tmp}"
    mv "${tmp}" "${SETTINGS_FILE}"
    log "Set statusLine in ${SETTINGS_FILE} to: ${command}"
  else
    warn "Could not parse ${SETTINGS_FILE}; statusLine not set"
  fi
  rm -f "${tmp}"
}

link_ponytail_config() {
  symlink_path "${AGENTS_DOTFILES}/ponytail-config.json" \
    "${XDG_CONFIG_HOME:-${HOME}/.config}/ponytail/config.json"
}

# One global rules file shared by Claude Code, Codex, and OpenCode.
link_instructions() {
  symlink_path "${AGENTS_DOTFILES}/AGENTS.md" "${CLAUDE_DIR}/CLAUDE.md"
  symlink_path "${AGENTS_DOTFILES}/AGENTS.md" "${CODEX_DIR}/AGENTS.md"
  symlink_path "${AGENTS_DOTFILES}/AGENTS.md" "${OPENCODE_CONFIG_DIR}/AGENTS.md"
  if [[ -x "${HOME}/.opencode/bin/opencode" && ! -e "${HOME}/.local/bin/opencode" ]]; then
    symlink_path "${HOME}/.opencode/bin/opencode" "${HOME}/.local/bin/opencode"
  fi
}

# ~/.agents/skills is read by Codex; Claude Code and Antigravity (agy) have their own folders.
link_skills() {
  local dir
  for dir in "${HOME}/.agents/skills" "${CLAUDE_DIR}/skills" "${HOME}/.gemini/config/skills"; do
    symlink_path "${AGENTS_DOTFILES}/skills/propsearch" "${dir}/propsearch"
  done
}

# Each plugins.txt line: <plugin@marketplace> <marketplace GitHub repo>.
install_claude_plugins() {
  local plugin repo installed markets

  if ! command -v claude >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
    warn "Skipping Claude plugins (claude or jq not found)"
    return 0
  fi
  if ! installed="$(claude plugin list --json </dev/null | jq -r '.[].id')"; then
    warn "Could not list Claude plugins (sign in to claude first, then re-run $0 --plugins-only)"
    return 0
  fi
  markets="$(claude plugin marketplace list --json </dev/null | jq -r '.[].repo // empty' || true)"
  while read -r plugin repo; do
    if grep -qxF "${plugin}" <<<"${installed}"; then
      log "Claude plugin ${plugin} already installed"
      continue
    fi
    if ! grep -qxF "${repo}" <<<"${markets}"; then
      claude plugin marketplace add "${repo}" </dev/null || { warn "Could not add marketplace ${repo}"; continue; }
    fi
    if claude plugin install "${plugin}" </dev/null; then
      log "Installed Claude plugin ${plugin}"
    else
      warn "Could not install Claude plugin ${plugin}"
    fi
  done < <(read_package_file "${AGENTS_DOTFILES}/plugins.txt")
}

install_codex_plugins() {
  local plugin repo

  if ! command -v codex >/dev/null 2>&1; then
    warn "Skipping Codex plugins (codex not found)"
    return 0
  fi
  while read -r plugin repo; do
    codex plugin marketplace add "${repo}" </dev/null >/dev/null || { warn "Codex: could not add marketplace ${repo}"; continue; }
    if codex plugin add "${plugin}" </dev/null >/dev/null; then
      log "Codex plugin ${plugin} installed; trust its hooks once with /hooks in codex"
    else
      warn "Codex: could not install plugin ${plugin}"
    fi
  done < <(read_package_file "${AGENTS_DOTFILES}/plugins.txt")
}

main() {
  case "${1:-}" in
    ""|--config-only|--plugins-only) ;;
    *) die "Usage: $0 [--config-only | --plugins-only]" ;;
  esac
  [[ $# -le 1 ]] || die "Usage: $0 [--config-only | --plugins-only]"

  check_clis
  if [[ "${1:-}" != --plugins-only ]]; then
    set_statusline
    link_ponytail_config
    link_instructions
    link_skills
  fi
  if [[ "${1:-}" != --config-only ]]; then
    install_claude_plugins
    install_codex_plugins
  fi
}

main "$@"
