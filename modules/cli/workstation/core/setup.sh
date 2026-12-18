#!/usr/bin/env bash

function sx::workstation::setup() {
  local -r preview="${1}"

  sx::require_macos
  sx::workstation::checkout

  local -r workspace="${SX_WORKSTATION_DIR}/modules/workspace"
  local -r playbook="${workspace}/macos/playbook.yml"
  local -r ansible="${SX_ANSIBLE_PLAYBOOK:-ansible-playbook}"
  local -r sudo_local="${SX_SUDO_LOCAL_PATH:-/etc/pam.d/sudo_local}"

  export ANSIBLE_CONFIG="${workspace}/ansible.cfg"

  sx::workstation::require_file "${playbook}"
  sx::workstation::require_file "${ANSIBLE_CONFIG}"

  local enrollment machine=personal
  if ! enrollment="$(profiles status -type enrollment 2>&1)"; then
    sx::log::fatal "Cannot read the MDM enrollment of this Mac: ${enrollment}"
  fi
  if [[ ${enrollment} == *'MDM enrollment: Yes'* ]]; then
    machine=work
  fi

  local -r homebrew="${SX_HOMEBREW_PATH:-/opt/homebrew/bin/brew}"
  if ! sx::os::is_command_available brew && [[ -x ${homebrew} ]]; then
    local environment
    environment="$("${homebrew}" shellenv)"
    eval "${environment}"
  fi
  if [[ ${ansible} != */* ]] && ! sx::os::is_command_available "${ansible}"; then
    if [[ ${preview} == true ]]; then
      sx::log::fatal "Preview requires ${ansible}"
    fi
    sx::require brew Homebrew
    brew install ansible
  fi
  sx::require "${ansible}"

  local options=()
  if ! grep --quiet --extended-regexp '^auth[[:space:]]+sufficient[[:space:]]+pam_tid\.so' "${sudo_local}" 2>/dev/null; then
    options+=(--ask-become-pass)
  fi
  if [[ ${preview} == true ]]; then
    options+=(--check --diff)
  fi
  options+=("${@:2}")

  sx::log::info "Machine: ${machine}"
  command "${ansible}" "${playbook}" --limit "${machine}" "${options[@]}" || return "${?}"

  local argument
  for argument in "${options[@]}"; do
    case "${argument}" in
      -C | --check | --list-* | --syntax-check | --version | -h | --help) return 0 ;;
    esac
  done

  if [[ -t 0 && -t 1 && ! -f ${HOME}/.config/op/plugins/npm.json ]]; then
    op plugin init npm
  fi
}
