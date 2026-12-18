#!/usr/bin/env bash

function sx::workstation::fmt() (
  sx::workstation::checkout
  sx::require docker

  cd -- "${SX_WORKSTATION_DIR}" || return 1

  local file_path shell_files=()
  while IFS= read -r -d '' file_path; do
    [[ -f ${file_path} && ! -L ${file_path} ]] && shell_files+=("./${file_path}")
  done < <(git ls-files --cached --others --exclude-standard -z -- '*.sh' ':(glob)**/.workrc')
  wait "${!}" || return "${?}"

  if [[ ${#shell_files[@]} -gt 0 ]]; then
    set -o noglob
    IFS='' shfmt --write "${shell_files[@]}"
  fi

  prettier --single-quote --write .
)
