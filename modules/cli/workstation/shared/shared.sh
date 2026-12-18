#!/usr/bin/env bash

function sx::workstation::require_file() {
  if [[ ! -f ${1} || ! -r ${1} ]]; then
    sx::log::fatal "Cannot read ${1}"
  fi
}

function sx::workstation::checkout() {
  local -r directory="${SX_WORKSTATION_DIR:-${HOME}/Code/Personal/workstation}"

  sx::workstation::require_file "${directory}/dotbot.conf.yaml"

  SX_WORKSTATION_DIR="$(cd -- "${directory}" && pwd -P)"
  export SX_WORKSTATION_DIR
}
