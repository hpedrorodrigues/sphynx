#!/usr/bin/env bash

function sx::github::email() {
  sx::github::check_requirements

  local -r username="${1}"
  local repositories_response
  repositories_response="$(gh api "users/${username}/repos?type=owner&sort=updated")" || return

  if ! echo "${repositories_response}" | jq --exit-status 'type == "array"' &>/dev/null; then
    local -r api_message="$(echo "${repositories_response}" | jq --raw-output '.message // empty')"
    sx::log::fatal "${api_message:-"Unexpected API response for user \"${username}\"."}"
  fi

  local repositories
  readarray -t repositories < <(echo "${repositories_response}" \
    | jq --raw-output '.[] | select(.fork==false) | .name')

  if [ "${#repositories[@]}" -eq 0 ]; then
    sx::log::fatal "No repositories found for user \"${username}\"."
  fi

  local commits
  for repository in "${repositories[@]}"; do
    commits="$(gh api "repos/${username}/${repository}/commits?author=${username}")" || return
    jq --raw-output '.[].commit.author.email' <<<"${commits}" | sort --unique
  done
}
