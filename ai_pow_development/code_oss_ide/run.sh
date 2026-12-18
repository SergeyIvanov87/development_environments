#!/bin/bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
    cat <<EOF
Usage: $0 <workspace directory> [container name suffix] [volume suffix]

  workspace directory     Existing directory to mount in the container (required).
  container name suffix   Optional; defaults to the workspace directory name.
  volume suffix           Optional; appended to volume names with an underscore.
                          Defaults to the container suffix; pass "" to use
                          the original unsuffixed volume names.

Missing volumes are created under the workspace's parent directory at
volumes_<container name suffix>/<volume name>. Existing volumes are reused.
EOF
    exit 0
fi

if [[ $# -lt 1 || $# -gt 3 || ! -d "$1" ]]; then
    echo "Usage: $0 <workspace directory> [container name suffix] [volume suffix]" >&2
    exit 1
fi
docker_socket_path=${DOCKER_SOCKET_PATH:-/run/user/1000/docker.sock}
workspace_path=$(realpath -- "$1")
container_suffix=${2:-$(basename -- "$workspace_path")}
if [[ ! "$container_suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
    echo "Container suffix must use letters, digits, underscores, dots or hyphens." >&2
    exit 1
fi
: "${DISPLAY:?Run from an X11/XWayland desktop with DISPLAY set}"
command -v xauth >/dev/null || { echo "Install xauth on the host first." >&2; exit 1; }

volume_suffix=${3-$container_suffix}
source "$(dirname -- "${BASH_SOURCE[0]}")/../volume_helpers.sh"
prepare_volumes "$workspace_path" "$container_suffix" "$volume_suffix" \
    code_oss_ide_env.{sshkeys,browser.data,settings,continue,codex,claude,opencode_config,opencode_data,opencode_state}.volume

container_name="code_oss_ide_env_${container_suffix}"
# Keep a private per-container cookie file on persistent host storage. Docker
# must be able to find the bind-mount source again after a container restart.
umask 077
xauth_dir="${XDG_STATE_HOME:-${HOME}/.local/state}/code-oss-ide/xauthority"
mkdir -p -- "$xauth_dir"
chmod 700 -- "$xauth_dir"
xauth_file=$(mktemp "${xauth_dir}/${container_name}.XXXXXX")
keep_xauth=false
# A failed launch has no container that needs the source; successful launches
# retain it until the user removes it after removing the container.
cleanup_xauth() {
    if [[ "$keep_xauth" != true ]]; then rm -f -- "$xauth_file"; fi
}
trap cleanup_xauth EXIT
# nlist selects the current display's entries from the host authority file.
# In its numeric format the first four hex digits are the address family;
# ffff (FamilyWild) helps clients match the entry despite differing hostnames.
# nmerge imports the transformed entries into the temporary authority file.
# This changes client-side matching, not the X server's authorization policy.
xauth nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$xauth_file" nmerge -
# Fail before starting a container if no authority entry was copied.
if [[ ! -s "$xauth_file" ]]; then
    echo "No Xauthority cookie found for DISPLAY=$DISPLAY." >&2
    exit 1
fi

# DISPLAY identifies the server; the /tmp/.X11-unix mount gives the client a
# path to its socket. Neither one by itself authorizes access to the display.
# XAUTHORITY points the client to the separate, read-only cookie-file mount.
# The client reads the cookie and presents it during X11 connection setup; the
# server decides whether to accept it. Read-only prevents modification, not
# reading or copying the cookie. A trusted X11 client can still access the session.
# Keep the host file so Docker can re-create the bind mount on restart.
# All AI credentials are supplied at runtime or entered in the extensions' login UI.
container_id=$(docker run -d --init --shm-size=256m \
    -e DISPLAY -e XAUTHORITY=/tmp/code-oss.Xauthority \
    -e OPENAI_API_KEY -e ANTHROPIC_API_KEY -e CLAUDE_CODE_OAUTH_TOKEN \
    --add-host=host.docker.internal:host-gateway \
    --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix,readonly \
    --mount "type=bind,src=${xauth_file},dst=/tmp/code-oss.Xauthority,readonly" \
    --mount "type=bind,src=${workspace_path},dst=/data" \
    --mount "type=bind,src=${docker_socket_path},dst=/var/run/docker.sock" \
    --mount "type=volume,src=code_oss_ide_env.sshkeys.volume${volume_suffix:+_$volume_suffix},dst=/sshkeys" \
    --mount "type=volume,src=code_oss_ide_env.browser.data.volume${volume_suffix:+_$volume_suffix},dst=/root/.config/mozilla/firefox" \
    --mount "type=volume,src=code_oss_ide_env.settings.volume${volume_suffix:+_$volume_suffix},dst=/root/.config/Code - OSS" \
    --mount "type=volume,src=code_oss_ide_env.continue.volume${volume_suffix:+_$volume_suffix},dst=/root/.continue" \
    --mount "type=volume,src=code_oss_ide_env.codex.volume${volume_suffix:+_$volume_suffix},dst=/root/.codex" \
    --mount "type=volume,src=code_oss_ide_env.claude.volume${volume_suffix:+_$volume_suffix},dst=/root/.claude" \
    --mount "type=volume,src=code_oss_ide_env.opencode_config.volume${volume_suffix:+_$volume_suffix},dst=/root/.config/opencode" \
    --mount "type=volume,src=code_oss_ide_env.opencode_data.volume${volume_suffix:+_$volume_suffix},dst=/root/.local/share/opencode" \
    --mount "type=volume,src=code_oss_ide_env.opencode_state.volume${volume_suffix:+_$volume_suffix},dst=/root/.local/state/opencode" \
    --tmpfs /tmp:rw,nosuid,nodev \
    --name "$container_name" \
    "${CODE_OSS_IMAGE:-is140608/code_oss_ide_env:latest}" /data)
keep_xauth=true
docker logs "$container_id"
echo "Started $container_name"
