#!/usr/bin/env bash

function sx::github::fetch::file() {
  sx::github::check_requirements

  local -r owner="${1}"
  local -r project_name="${2}"
  local -r filepath="${3}"

  gh api "repos/${owner}/${project_name}/contents/${filepath}?ref=master" \
    --header 'Accept: application/vnd.github.raw+json'
}
