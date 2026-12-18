#!/usr/bin/env bash

function sx::workstation::sync() {
  sx::require_supported_os
  sx::workstation::checkout

  local -r dotbot="${SX_DOTBOT:-dotbot}"
  local -r public="${DOTBOT_CONFIG_FILE:-${SPHYNX_DIR}/modules/dotfiles/dotbot.conf.yaml}"

  sx::workstation::require_file "${public}"
  sx::require "${dotbot}"

  local -r private="${SX_WORKSTATION_DIR}/dotbot.conf.yaml"

  local manifest
  for manifest in "${public}" "${private}"; do
    command "${dotbot}" --config-file "${manifest}" \
      || sx::log::fatal "Dotbot failed for ${manifest}" "${?}"
  done
}
