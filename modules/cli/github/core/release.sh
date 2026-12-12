#!/usr/bin/env bash

function sx::github::release::list() {
  sx::github::check_requirements

  local -r username="${1}"
  local -r project_name="${2}"

  local releases_output
  releases_output="$(gh api "repos/${username}/${project_name}/releases")" || return

  if [ -z "${releases_output}" ]; then
    sx::log::fatal 'No releases found'
  fi

  jq --raw-output '"TAG, DRAFT, PRERELEASE, CREATED_AT, URL",
    (.[] | [.tag_name, .draft, .prerelease, .created_at, .html_url] | join(", "))' \
    <<<"${releases_output}" | column -t -s ','
}

function sx::github::release::download_assets() {
  sx::github::check_requirements

  local -r username="${1}"
  local -r project_name="${2}"

  local -r repository="${username}/${project_name}"
  local release tag_name tarball_url zipball_url
  release="$(gh api "repos/${repository}/releases/latest")" || return
  read -r tag_name tarball_url zipball_url < <(
    jq --raw-output '[.tag_name, .tarball_url, .zipball_url] | @tsv' <<<"${release}"
  )

  if [ -z "${tag_name}" ]; then
    sx::log::fatal 'No release or assets found'
  fi

  local options selected
  options="$(
    {
      echo "${project_name}-${tag_name}.tar.gz, ${tarball_url}"
      echo "${project_name}-${tag_name}.zip, ${zipball_url}"
      jq --raw-output '.assets[] | [.name, .browser_download_url] | join(", ")' <<<"${release}"
    } | column -t -s ','
  )"
  selected="$(sx::select_one 'Please, choose the file' <<<"${options}")" || return 0
  [ -n "${selected}" ] || return 0

  local name url
  read -r name url <<<"${selected}"
  if [ -f "${name}" ]; then
    sx::log::fatal "A file named \"${name}\" already exists"
  fi

  local download_options
  case "${url}" in
    "${tarball_url}") download_options=(--archive tar.gz) ;;
    "${zipball_url}") download_options=(--archive zip) ;;
    *)
      local pattern="${name}" character
      for character in "\\" '[' ']' '*' '?'; do
        pattern="${pattern//"${character}"/\\${character}}"
      done
      download_options=(--pattern "${pattern}")
      ;;
  esac

  sx::log::info "Downloading \"${url}\" into \"${name}\"...\n"
  gh release download --repo "${repository}" --output "./${name}" "${download_options[@]}" -- "${tag_name}" || return
  sx::log::info "Done! (File: ${name})"
}
