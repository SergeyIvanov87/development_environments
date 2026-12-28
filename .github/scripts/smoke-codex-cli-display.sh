#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/smoke-helpers.sh"

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
launchers="$repo/ai_pow_development/codex_cli"
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/codex-cli-display.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin" "$work/project with spaces/workspace"
workspace=$(realpath -- "$work/project with spaces/workspace")

export DISPLAY=:99
export DOCKER_ARGS="$work/docker-args"
export TMPDIR="$work"
export XAUTH_FILE_LOG="$work/xauthority-path"
export PATH="$work/bin:$PATH"

cat > "$work/bin/docker" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  info|"volume inspect "*) exit 0 ;;
  "run "*)
    authority=$(cat "$XAUTH_FILE_LOG")
    test "$(stat -c '%a' "$authority")" = 600
    test "$(cat "$authority")" = 'ffff mock-cookie'
    printf '%s\n' "$@" > "$DOCKER_ARGS"
    exit "${MOCK_DOCKER_EXIT:-0}"
    ;;
  "exec "*)
    printf '%s\n' "$@" > "$DOCKER_ARGS"
    ;;
  *) printf 'Unexpected Docker command: %s\n' "$*" >&2; exit 1 ;;
esac
MOCK
cat > "$work/bin/xhost" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
echo "Unexpected xhost invocation" >&2
exit 1
MOCK
cat > "$work/bin/xauth" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$*" == "nlist $DISPLAY" ]]; then
  if [[ "${MOCK_NO_COOKIE:-0}" == 0 ]]; then
    printf '%s\n' '0100 mock-cookie'
  fi
elif [[ $# == 4 && $1 == -f && $3 == nmerge && $4 == - ]]; then
  printf '%s\n' "$2" > "$XAUTH_FILE_LOG"
  cat > "$2"
else
  exit 1
fi
MOCK
chmod +x "$work/bin/docker" "$work/bin/xhost" "$work/bin/xauth"

mock_socket="$work/mock.sock"
create_mock_socket "$mock_socket"
test -S "$mock_socket"

check_launch() {
  local script=$1 container_suffix=$2 volume_suffix=$3 socket_source=$4
  shift 4
  local -a socket_mount=()
  if [[ -n "$socket_source" ]]; then
    socket_mount=(--mount "type=bind,src=$socket_source,dst=/var/run/docker.sock")
  fi

  echo "Checking $script (container suffix: $container_suffix, volume suffix: $volume_suffix)"
  rm -f -- "$DOCKER_ARGS" "$XAUTH_FILE_LOG"
  "$launchers/$script" "$workspace" "$@"

  local authority
  authority=$(cat "$XAUTH_FILE_LOG")
  test ! -e "$authority"
  diff -u <(printf '%s\n' run --rm -it \
    -e "DISPLAY=$DISPLAY" -e XAUTHORITY=/tmp/codex-cli.Xauthority \
    --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix,readonly \
    --mount "type=bind,src=$authority,dst=/tmp/codex-cli.Xauthority,readonly" --device=/dev/dri:/dev/dri \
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

echo "Checking missing Xauthority cookie and failed Docker launch"
rm -f -- "$DOCKER_ARGS"
if MOCK_NO_COOKIE=1 "$launchers/run_display.sh" "$workspace" 2>"$work/launch-error"; then
  echo "Launcher accepted an empty Xauthority file" >&2
  exit 1
fi
grep -Fq 'No Xauthority cookie found' "$work/launch-error"
test ! -e "$DOCKER_ARGS"
test ! -e "$(cat "$XAUTH_FILE_LOG")"

result=0
MOCK_DOCKER_EXIT=42 "$launchers/run_display.sh" "$workspace" || result=$?
test "$result" = 42
test ! -e "$(cat "$XAUTH_FILE_LOG")"

echo "Checking extra program argument forwarding"
"$launchers/exec_display_extra.sh" display geany '/data/my file.cpp' '/data/other file.cpp' ''
diff -u <(printf '%s\n' exec -d codex_cli_env_display geany '/data/my file.cpp' '/data/other file.cpp' '') "$DOCKER_ARGS"
