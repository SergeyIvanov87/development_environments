#!/bin/bash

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

WORKSPACE_PATH="${1:-}"
CONTAINER_NAME_SUFFIX="${2:-}"
DOCKER_SOCKET_PATH="${DOCKER_SOCKET_PATH:-/run/user/1000/docker.sock}"

if [ -z "$WORKSPACE_PATH" ] || [ ! -d "$WORKSPACE_PATH" ]; then
    echo "Usage: $0 <workspace directory> [container name suffix] [volume suffix]" >&2
    exit 1
fi


WORKSPACE_PATH=$(realpath -- "$WORKSPACE_PATH") || exit 1
if [ -z "$CONTAINER_NAME_SUFFIX" ]; then
    CONTAINER_NAME_SUFFIX=$(basename "${WORKSPACE_PATH}")
fi

VOLUME_SUFFIX="${3-$CONTAINER_NAME_SUFFIX}"

if [[ ! "$CONTAINER_NAME_SUFFIX" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
    echo "Invalid container name suffix." >&2
    exit 1
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../volume_helpers.sh"
prepare_volumes "$WORKSPACE_PATH" "$CONTAINER_NAME_SUFFIX" "$VOLUME_SUFFIX" cursor_ide_env.sshkeys.volume cursor_ide_env.browser.data.volume cursor_ide_env.cursor.data.volume || exit 1

xhost +local:

docker run -d -e \
    "DISPLAY=$DISPLAY" --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix --device=/dev/dri:/dev/dri \
    -v /run/user/1000/pulse/native:/tmp/pulse-socket -e PULSE_SERVER=unix:/tmp/pulse-socket --device=/dev/snd  \
    --mount "type=bind,src=${WORKSPACE_PATH},dst=/data" \
    --mount "type=bind,src=${DOCKER_SOCKET_PATH},dst=/var/run/docker.sock" \
    -v "cursor_ide_env.sshkeys.volume${VOLUME_SUFFIX:+_$VOLUME_SUFFIX}:/sshkeys" \
    -v "cursor_ide_env.browser.data.volume${VOLUME_SUFFIX:+_$VOLUME_SUFFIX}:/root/.config/mozilla/firefox" \
    -v "cursor_ide_env.cursor.data.volume${VOLUME_SUFFIX:+_$VOLUME_SUFFIX}:/root/.cursor" \
    --name cursor_ide_env_${CONTAINER_NAME_SUFFIX} \
    is140608/cursor_ide_env:latest

RET=$?
if [ $RET -ne 0 ]; then
    echo "Container cannot be started"
    exit ${RET}
fi

docker logs cursor_ide_env_${CONTAINER_NAME_SUFFIX}
