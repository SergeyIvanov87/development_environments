#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || ! -d "$1" ]]; then
  echo "Usage: $0 <workspace directory> [container name suffix] [volume suffix]" >&2
  exit 1
fi
workspace=$(realpath -- "$1")
suffix=${2:-$(basename "$workspace")}
volume_suffix=${3-$suffix}
if [[ ! "$suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
  echo "Invalid container name suffix." >&2
  exit 1
fi

DOCKER_SOCKET_PATH="${DOCKER_SOCKET_PATH:-/run/user/1000/docker.sock}"

source "$(dirname -- "${BASH_SOURCE[0]}")/../volume_helpers.sh"
source "$(dirname -- "${BASH_SOURCE[0]}")/display_helpers.sh"
prepare_xauthority
prepare_volumes "$workspace" "$suffix" "$volume_suffix" codex_cli_env.sshkeys.volume codex_cli_env.browser.data.volume codex_cli_env.codex.data.volume

docker run --rm -it \
  -e "DISPLAY=$DISPLAY" -e XAUTHORITY=/tmp/codex-cli.Xauthority \
  --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix,readonly \
  --mount "type=bind,src=$xauth_file,dst=/tmp/codex-cli.Xauthority,readonly" --device=/dev/dri:/dev/dri \
  -v /run/user/1000/pulse/native:/tmp/pulse-socket -e PULSE_SERVER=unix:/tmp/pulse-socket --device=/dev/snd  \
  --mount "type=bind,src=$workspace,dst=/data" \
  --mount "type=bind,src=${DOCKER_SOCKET_PATH},dst=/var/run/docker.sock" \
  -v "codex_cli_env.sshkeys.volume${volume_suffix:+_$volume_suffix}:/sshkeys" \
  -v "codex_cli_env.browser.data.volume${volume_suffix:+_$volume_suffix}:/root/.config/mozilla/firefox" \
  -v "codex_cli_env.codex.data.volume${volume_suffix:+_$volume_suffix}:/root/.codex" \
  --name "codex_cli_env_$suffix" is140608/codex_cli_env:latest
