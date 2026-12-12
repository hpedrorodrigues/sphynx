#!/usr/bin/env bash

export DOTBOT_CONFIG_FILE="${DOTBOT_CONFIG_FILE:-${SPHYNX_DIR}/modules/dotfiles/dotbot.conf.yaml}"

export SX_DOTBOT="${SX_DOTBOT:-dotbot}"

function sx::workspace::setup_dotfiles() {
  sx::workspace::check_requirements
  sx::workspace::require_homebrew
  sx::workspace::install_dependencies

  if ! sx::os::is_command_available "${SX_DOTBOT}" && ! [ -f "${SX_DOTBOT}" ]; then
    sx::log::fatal "The command-line \"${SX_DOTBOT}\" is not available"
  fi

  command "${SX_DOTBOT}" -c "${DOTBOT_CONFIG_FILE}"
}
