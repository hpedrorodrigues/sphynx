#!/usr/bin/env bash

## Base function to help me handle personal projects
##
## e.g. management <directory> <action>
function management() {
  local -r directory="${1:-}"
  local -r action="${2:-}"

  if [ -z "${directory}" ]; then
    echo "!!! No directory provided." >&2
    return 1
  fi

  case "${action}" in
    code | editor)
      command "${UI_EDITOR:${VISUAL:-${EDITOR:-vi}}}" "${directory}"
      ;;
    go | j | jump)
      cd "${directory}" || return 1
      ;;
    status)
      (cd "${directory}" && git status)
      ;;
    repo)
      (cd "${directory}" && sx git open)
      ;;
    run)
      # shellcheck disable=SC2068  # Double quote array expansions
      (cd "${directory}" && ${@:3})
      ;;
    pull)
      (
        cd "${directory}" \
          && git add -A \
          && git stash \
          && ggpull \
          && git stash apply
      )
      ;;
    push)
      (
        cd "${directory}" \
          && git add -A \
          && git commit -m "[Auto] Updating" \
          && ggpush
      )
      ;;
    *)
      echo "!!! No supported action: \"${action}\"" >&2
      echo '!!!' >&2
      echo '!!! Available actions:' >&2
      echo '!!!   - code | editor' >&2
      echo '!!!   - go | j | jump' >&2
      echo '!!!   - status' >&2
      echo '!!!   - repo' >&2
      echo '!!!   - run' >&2
      echo '!!!   - pull' >&2
      echo '!!!   - push' >&2
      return 1
      ;;
  esac
}

## Function to help me handle the sphynx repository
##
## e.g. sphynx code
## e.g. sphynx status
function sphynx() {
  # shellcheck disable=SC2086  # quote this to prevent word splitting
  # shellcheck disable=SC2048  # Use "$@" (with quotes) to prevent whitespace problems
  management "${SPHYNX_DIR}" ${*}
}

## Function to help me handle the workstation repository
##
## e.g. workstation code
## e.g. workstation push
function workstation() {
  # shellcheck disable=SC2086  # quote this to prevent word splitting
  # shellcheck disable=SC2048  # Use "$@" (with quotes) to prevent whitespace problems
  management "${WORKSTATION_DIR}" ${*}
}

## Function to help me handle the notes repository
##
## e.g. notes code
## e.g. notes push
function notes() {
  # shellcheck disable=SC2086  # quote this to prevent word splitting
  # shellcheck disable=SC2048  # Use "$@" (with quotes) to prevent whitespace problems
  management "${NOTES_DIR}" ${*}
}
