#!/usr/bin/env bash

function sx::k8s::shell() {
  sx::k8s::check_requirements

  local -r query="${1:-}"
  local -r use_ssm="${2:-false}"
  local -r context="${3:-$(sx::k8s::current_context)}"
  local -r selector="${4:-}"
  local -r node="${5:-}"

  sx::k8s::validate_context "${context}"
  sx::k8s::ensure_api_access "${context}"

  if [ -n "${node}" ]; then
    sx::k8s_command::run_on_node "${node}" "${context}" "${@:6}"
    return
  fi

  local -r options="$(sx::k8s::nodes "${query}" true "${context}" "${selector}")"

  if [ -z "${options}" ]; then
    sx::log::fatal 'No nodes found'
  fi

  local -r selected="$(sx::select_one 'Please, choose the node' 1 <<<"${options}")"

  if [ -n "${selected}" ]; then
    if ${use_ssm}; then
      sx::k8s_command::ssm "${selected}" "${context}"
    else
      sx::k8s_command::shell "${selected}" "${context}"
    fi
  fi
}

function sx::k8s_command::run_on_node() {
  local -r node="${1}"
  local -r context="${2}"
  shift 2

  local scope
  readarray -t scope < <(sx::k8s::context_flags "${context}")
  sx::k8s::cli "${scope[@]}" get node "${node}" --output name >/dev/null

  scope+=(--namespace default)
  local interrupted=0
  trap 'interrupted=129' HUP
  trap 'interrupted=130' INT
  trap 'interrupted=143' TERM

  local pod
  pod="$(
    sx::k8s::cli "${scope[@]}" create --filename - --output name <<EOF
{
  "apiVersion": "v1",
  "kind": "Pod",
  "metadata": {"generateName": "sphynx-shell-", "labels": {"app": "sphynx-shell"}},
  "spec": {
    "nodeName": "${node}",
    "hostPID": true,
    "restartPolicy": "Never",
    "terminationGracePeriodSeconds": 1,
    "containers": [{
      "name": "sphynx-shell",
      "image": "alpine",
      "securityContext": {"privileged": true},
      "command": ["sleep", "infinity"]
    }]
  }
}
EOF
  )"

  # shellcheck disable=SC2064
  trap "sx::k8s_command::cleanup_node_shell ${context@Q} ${pod@Q}" EXIT

  local client='' status=0
  if ((interrupted == 0)); then
    "${SX_K8SCTL}" "${scope[@]}" wait "${pod}" --for=condition=Ready --timeout=60s >/dev/null &
    client="${!}"
    wait "${client}" || status="${?}"
  fi
  if ((interrupted == 0 && status == 0)); then
    "${SX_K8SCTL}" "${scope[@]}" exec "${pod}" --container sphynx-shell -- \
      nsenter --target 1 --mount --uts --ipc --net --pid --root --wd -- "${@}" &
    client="${!}"
    wait "${client}" || status="${?}"
  fi
  if ((interrupted)); then
    if [ -n "${client}" ]; then
      kill -s TERM "${client}" 2>/dev/null || true
      wait "${client}" 2>/dev/null || true
    fi
    return "${interrupted}"
  fi
  return "${status}"
}

function sx::k8s_command::cleanup_node_shell() {
  local -r status="${?}"
  local -r context="${1}"
  local -r pod="${2}"

  local scope
  readarray -t scope < <(sx::k8s::scope_flags default false '' "${context}")
  if ! sx::k8s::cli "${scope[@]}" delete "${pod}" \
    --ignore-not-found --wait=false --request-timeout "${SX_K8S_REQUEST_TIMEOUT}" >/dev/null; then
    sx::log::err "Failed to clean up ${pod} in context ${context:-<current>}, namespace default."
    if [ "${status}" -eq 0 ]; then
      exit 1
    fi
  fi
}

function sx::k8s_command::ssm() {
  sx::require 'aws' 'aws-cli'

  local -r node_name="$(echo "${1}" | awk '{ print $1 }')"
  local -r context="${2:-}"

  local context_flags
  readarray -t context_flags < <(sx::k8s::context_flags "${context}")

  local -r provider_id="$(
    sx::k8s::cli "${context_flags[@]}" get nodes \
      --no-headers \
      --output 'custom-columns=NAME:.metadata.name,PROVIDER_ID:.spec.providerID' \
      | grep "${node_name}" \
      | awk '{ print $2 }'
  )"

  local -r instance_id="$(echo "${provider_id}" | cut -d '/' -f 5)"
  local -r region="$(echo "${provider_id}" | cut -d '/' -f 4 | sed 's/.\{1\}$//')"

  sx::log::info "Opening shell in node \"${node_name}\" (${instance_id} - ${region}) using AWS SSM Agent"

  aws ssm start-session \
    --target "${instance_id}" \
    --region "${region}"
}

function sx::k8s_command::shell() {
  local -r node_name="$(echo "${1}" | awk '{ print $1 }')"
  local -r context="${2:-}"

  local context_flags
  readarray -t context_flags < <(sx::k8s::context_flags "${context}")

  local -r image_name='alpine'
  local -r container_name='sphynx-shell'
  local -r namespace='default'

  local -r pod_hash="$(uuidgen | cut -d '-' -f 1 | tr '[:upper:]' '[:lower:]')"
  local -r pod_name="${container_name}-${pod_hash}"
  local -r overrides="$(
    cat <<EOF
{
  "spec": {
    "nodeName": "${node_name}",
    "hostPID": true,
    "containers": [
      {
        "securityContext": {
          "privileged": true
        },
        "image": "${image_name}",
        "name": "${container_name}",
        "stdin": true,
        "stdinOnce": true,
        "tty": true,
        "command": [
          "nsenter",
          "--target",
          "1",
          "--mount",
          "--uts",
          "--ipc",
          "--net",
          "--pid",
          "--",
          "/bin/bash",
          "-c",
          "PS1='${SX_PS1//\\/\\\\}' exec /bin/bash --login"
        ]
      }
    ]
  }
}
EOF
  )"

  sx::log::info "Opening shell in node \"${node_name}\" using \"/bin/bash\".\n"
  sx::log::info "If you don't see a command prompt, try pressing enter."

  sx::k8s::cli "${context_flags[@]}" run "${pod_name}" \
    --rm \
    --stdin \
    --tty \
    --image "${image_name}" \
    --overrides="${overrides}" \
    --namespace "${namespace}" \
    --image-pull-policy 'Always' \
    --restart 'Never' \
    --labels "app=${container_name}" \
    --env 'SOURCE=sphynx' \
    --quiet \
    --grace-period '1'

  local -r remaining_pod="$(
    sx::k8s::cli "${context_flags[@]}" get pods \
      --namespace "${namespace}" \
      --selector "app=${container_name}" 2>/dev/null
  )"

  if [ -n "${remaining_pod}" ]; then
    sx::log::warn "Deleting remaining pod ${pod_name}"
    sx::k8s::cli "${context_flags[@]}" delete pod "${pod_name}" --namespace "${namespace}"
  fi
}
