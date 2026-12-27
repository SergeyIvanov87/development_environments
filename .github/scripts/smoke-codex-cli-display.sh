#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
launchers="$repo/ai_pow_development/codex_cli"
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/codex-cli-display.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin" "$work/project with spaces/workspace"
workspace=$(realpath -- "$work/project with spaces/workspace")

export DISPLAY=:99
export DOCKER_ARGS="$work/docker-args"
export XHOST_ARGS="$work/xhost-args"
export PATH="$work/bin:$PATH"

cat > "$work/bin/docker" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  info|"volume inspect "*) exit 0 ;;
  "run "*)
    test -f "$XHOST_ARGS"
    printf '%s\n' "$@" > "$DOCKER_ARGS"
    ;;
  *) printf 'Unexpected Docker command: %s\n' "$*" >&2; exit 1 ;;
esac
MOCK
cat > "$work/bin/xhost" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$@" > "$XHOST_ARGS"
MOCK
chmod +x "$work/bin/docker" "$work/bin/xhost"

mock_socket="$work/mock.sock"
python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' "$mock_socket"
test -S "$mock_socket"

check_launch() {
  local script=$1 container_suffix=$2 volume_suffix=$3 socket_source=$4
  shift 4
  local -a socket_mount=()
  if [[ -n "$socket_source" ]]; then
    socket_mount=(--mount "type=bind,src=$socket_source,dst=/var/run/docker.sock")
  fi

  echo "Checking $script (container suffix: $container_suffix, volume suffix: $volume_suffix)"
  rm -f -- "$DOCKER_ARGS" "$XHOST_ARGS"
  "$launchers/$script" "$workspace" "$@"

  diff -u <(printf '%s\n' '+local:') "$XHOST_ARGS"
  diff -u <(printf '%s\n' run --rm -it \
    -e "DISPLAY=$DISPLAY" --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix --device=/dev/dri:/dev/dri \
    -v /run/user/1000/pulse/native:/tmp/pulse-socket -e PULSE_SERVER=unix:/tmp/pulse-socket --device=/dev/snd \
    --mount "type=bind,src=$workspace,dst=/data" "${socket_mount[@]}" \
    -v "codex_cli_env.sshkeys.volume${volume_suffix:+_$volume_suffix}:/sshkeys" \
    -v "codex_cli_env.browser.data.volume${volume_suffix:+_$volume_suffix}:/root/.config/mozilla/firefox" \
    -v "codex_cli_env.codex.data.volume${volume_suffix:+_$volume_suffix}:/root/.codex" \
    --name "codex_cli_env_$container_suffix" is140608/codex_cli_env:latest) "$DOCKER_ARGS"
}

export DOCKER_SOCKET_PATH="$mock_socket"
check_launch run_display.sh workspace workspace ''
check_launch run_display_docker_socket.sh display custom "$mock_socket" display custom
unset DOCKER_SOCKET_PATH
check_launch run_display_docker_socket.sh display '' /run/user/1000/docker.sock display ''
