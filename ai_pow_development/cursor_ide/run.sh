#!/bin/bash

WORKSPACE_PATH="${1}"
CONTAINER_NAME_SUFFIX="${2}"
DOCKER_SOCKET_PATH="${DOCKER_SOCKET_PATH:-/run/user/1000/docker.sock}"

if [ -z ${WORKSPACE_PATH} ]; then
    echo "ERROR: WORKSPACE_PATH is empty. Usage ./run.sh <workspace path> <desired suffix to a name of the container to run>"
fi


if [ -z ${CONTAINER_NAME_SUFFIX} ]; then
    CONTAINER_NAME_SUFFIX=$(basename "${WORKSPACE_PATH}")
fi

xhost +local:

docker run -d -e \
    "DISPLAY=$DISPLAY" --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix --device=/dev/dri:/dev/dri \
    -v /run/user/1000/pulse/native:/tmp/pulse-socket -e PULSE_SERVER=unix:/tmp/pulse-socket --device=/dev/snd  \
    --mount type=bind,src=${WORKSPACE_PATH},dst=/data \
    --mount "type=bind,src=${DOCKER_SOCKET_PATH},dst=/var/run/docker.sock" \
    -v sys_devel_env.sshkeys.volume:/sshkeys \
    -v cursor_ide_env.browser.data.volume:/root/.config/mozilla/firefox \
    -v cursor_ide_env.cursor.data.volume:/root/.cursor \
    --name cursor_ide_env_${CONTAINER_NAME_SUFFIX} \
    is140608/cursor_ide_env:latest

RET=$?
if [ $RET -ne 0 ]; then
    echo "Container cannot be started"
    exit ${RET}
fi

docker logs cursor_ide_env_${CONTAINER_NAME_SUFFIX}
