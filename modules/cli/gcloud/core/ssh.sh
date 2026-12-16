#!/usr/bin/env bash

function sx::gcloud::ssh() {
  sx::gcloud::check_requirements

  local -r query="${1:-}"
  local -r list_instances="${2:-false}"
  local -r project="${3:-}"
  local -r iap="${4:-false}"

  if ${list_instances}; then
    local -r instances="$(sx::gcloud_command::ssh::search "${query}" "${project}")"

    if [ -z "${instances}" ]; then
      sx::log::fatal 'No instances found'
    fi

    sx::log::info "${instances}"
  else
    local -r options="$(sx::gcloud_command::ssh::search "${query}" "${project}")"

    if [ -z "${options}" ]; then
      sx::log::fatal 'No instances found'
    fi

    local -r selected="$(sx::select_one 'Please, choose the instance' <<<"${options}")"

    if [ -n "${selected}" ]; then
      local -r name="$(echo "${selected}" | awk '{ print $1 }')"
      local -r zone="$(echo "${selected}" | awk '{ print $2 }')"

      sx::gcloud_command::ssh::connect "${name}" "${zone}" "${project}" "${iap}"
    fi
  fi
}

function sx::gcloud_command::ssh::search() {
  local -r query="${1:-}"
  local -r project="${2:-}"

  local flags=''
  if [ -n "${project}" ]; then
    flags=" --project ${project}"
  fi

  if [ -n "${query}" ]; then
    local -r selector="$(echo "${query}" | sx::string::lowercase)"
  else
    local -r selector='.*'
  fi

  # shellcheck disable=SC2086  # quote this to prevent word splitting
  sx::gcloud::cli compute instances list \
    --format='value[separator=","](name, zone, status)' \
    ${flags} \
    | column -t -s ',' \
    | grep -E "${selector}" 2>/dev/null
}

function sx::gcloud_command::ssh::connect() {
  local -r name="${1}"
  local -r zone="${2}"
  local -r project="${3:-}"
  local -r iap="${4:-false}"

  local flags=''
  if [ -n "${project}" ]; then
    flags+=" --project ${project}"
  fi

  # shellcheck disable=SC2086  # quote this to prevent word splitting
  local -r instance="$(
    sx::gcloud::cli compute instances describe "${name}" \
      --zone "${zone}" \
      --format='value[separator=","](id, networkInterfaces[0].networkIP, metadata.items.enable-oslogin)' \
      ${flags}
  )"
  local -r instance_id="$(echo "${instance}" | cut -d ',' -f 1)"
  local -r internal_ip="$(echo "${instance}" | cut -d ',' -f 2)"

  if [ -z "${instance_id}" ] || [ -z "${internal_ip}" ]; then
    sx::log::fatal "Could not read the instance \"${name}\" (${zone})"
  fi

  local os_login
  os_login="$(echo "${instance}" | cut -d ',' -f 3)"
  if [ -z "${os_login}" ]; then
    # shellcheck disable=SC2086  # quote this to prevent word splitting
    os_login="$(
      sx::gcloud::cli compute project-info describe \
        --format='value(commonInstanceMetadata.items.enable-oslogin)' \
        ${flags}
    )"
  fi

  local username
  if [ "$(echo "${os_login}" | sx::string::lowercase)" = 'true' ]; then
    username="$(sx::gcloud_command::ssh::os_login_username || true)"
  else
    username="$(id -un)"
  fi

  if [ -z "${username}" ]; then
    sx::log::fatal 'Could not read the user name of the OS Login profile'
  fi

  local -r ssh_flags=(
    -o "UserKnownHostsFile=${HOME}/.ssh/google_compute_known_hosts"
    -o "HostKeyAlias=compute.${instance_id}"
    -o 'StrictHostKeyChecking=ask'
    -o 'CheckHostIP=no'
  )

  sx::log::info "Connecting to instance \"${name}\" (${zone}) as \"${username}\"\n"

  if ${iap}; then
    # shellcheck disable=SC2086  # quote this to prevent word splitting
    sx::gcloud::cli compute ssh "${username}@${name}" \
      --plain \
      --tunnel-through-iap \
      --zone "${zone}" \
      ${flags} \
      -- "${ssh_flags[@]}"
  else
    # shellcheck disable=SC2029  # the expansion is the destination, not a remote command
    ssh "${ssh_flags[@]}" "${username}@${internal_ip}"
  fi
}

function sx::gcloud_command::ssh::os_login_username() {
  sx::gcloud::cli compute os-login describe-profile \
    --flatten='posixAccounts[]' \
    --format='csv[no-heading](posixAccounts.primary, posixAccounts.username)' \
    | grep --max-count=1 '^True,' \
    | cut -d ',' -f 2
}
