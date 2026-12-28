#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/smoke-helpers.sh"

image=${1:?Pass the image name}
launcher=${2:-run.sh}
suffix="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
case "$image" in
  sys_devel_env)
    directory=system_development
    case "$launcher" in
      run.sh) ;;
      run_docker_socket.sh) suffix+="-socket" ;;
      *) echo "Unknown sys_devel launcher: $launcher" >&2; exit 1 ;;
    esac
    container="sys_devel_env_cont_$suffix"
    ;;
  codex_ide_env|cursor_ide_env)
    directory="ai_pow_development/${image%_env}"
    container="${image}_$suffix"
    ;;
  *) echo "Unknown image: $image" >&2; exit 1 ;;
esac
ssh_volume="${image}.sshkeys.volume_$suffix"
browser_volume="${image}.browser.data.volume_$suffix"
volumes=("$ssh_volume" "$browser_volume")
case "$image" in
  codex_ide_env) volumes+=("codex_ide_env.codex.data.volume_$suffix") ;;
  cursor_ide_env) volumes+=("cursor_ide_env.cursor.data.volume_$suffix") ;;
esac
work_dir=$(mktemp -d "${RUNNER_TEMP}/ide-smoke.XXXXXX")
xvfb_pid=
# Print diagnostics and remove the test resources.
cleanup() {
  result=$?
  echo "Smoke-test exit code: $result"
  docker logs "$container" 2>&1 || true
  docker top "$container" || true
  docker rm -f "$container" >/dev/null 2>&1 || true
  docker volume rm "${volumes[@]}" >/dev/null 2>&1 || true
  if [[ -n "$xvfb_pid" ]]; then
    kill "$xvfb_pid" 2>/dev/null || true
    wait "$xvfb_pid" 2>/dev/null || true
  fi
  # Container processes can create root-owned files in these test volumes.
  if ! sudo rm -rf -- "$work_dir"; then
    echo "Could not remove test directory: $work_dir" >&2
    [[ $result -ne 0 ]] || result=1
  fi
  exit "$result"
}
trap cleanup EXIT
# Provide a temporary key so startup does not ask to create one.
mkdir -p "$work_dir/workspace" "$work_dir/bin"
if [[ "$image" == sys_devel_env ]]; then
  source ./volume_helpers.sh
  prepare_volumes "$work_dir/workspace" "$suffix" "$suffix" \
    sys_devel_env.sshkeys.volume sys_devel_env.browser.data.volume
  ssh_dir=$(docker volume inspect --format '{{.Options.device}}' "$ssh_volume")
  ssh-keygen -q -t ed25519 -N '' -f "$ssh_dir/github_sshkey"
else
  mkdir -p "$work_dir/ssh"
  ssh-keygen -q -t ed25519 -N '' -f "$work_dir/ssh/github_sshkey"
  docker volume create -d local -o type=none -o "device=$work_dir/ssh" -o o=bind "$ssh_volume" >/dev/null
fi

export DISPLAY=:99
start_smoke_xvfb "$work_dir/xvfb.log" -ac
create_smoke_kitty_wrapper "$work_dir/kitty"
export SMOKE_KITTY_WRAPPER="$work_dir/kitty"
# Hosted runners may have neither GPU nor audio devices. Preserve every other
# docker argument and use real devices when available.
real_docker=$(command -v docker)
export real_docker
cat > "$work_dir/bin/docker" <<'WRAPPER'
#!/usr/bin/env bash
args=()
# Add the Kitty wrapper only when starting the container.
if [[ "${1:-}" == run ]]; then
  args+=(run --mount "type=bind,src=${SMOKE_KITTY_WRAPPER},dst=/usr/local/bin/kitty,readonly")
  shift
fi
for arg in "$@"; do
  case "$arg" in
    --device=/dev/dri:/dev/dri) [[ -e /dev/dri ]] || continue ;;
    --device=/dev/snd) [[ -e /dev/snd ]] || continue ;;
  esac
  args+=("$arg")
done
exec "$real_docker" "${args[@]}"
WRAPPER
chmod +x "$work_dir/bin/docker"
export PATH="$work_dir/bin:$PATH"
if [[ "$image" != sys_devel_env || "$launcher" == run_docker_socket.sh ]]; then
  export DOCKER_SOCKET_PATH="$work_dir/mock.sock"
  create_mock_socket "$DOCKER_SOCKET_PATH"
fi
bash "$directory/$launcher" "$work_dir/workspace" "$suffix"
if [[ "$launcher" == run_docker_socket.sh ]]; then
  docker exec "$container" test -S /var/run/docker.sock
fi

deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
  [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || { echo 'Container stopped' >&2; exit 1; }
  processes=$(docker exec "$container" ps -eo comm=,args=) || processes=
  printf '%s\n' "$processes"
  if desktop_processes_running "$image" "$processes"; then
    echo "Expected application processes are running"
    exit 0
  fi
  sleep 3
done
echo 'Expected application processes did not start within 180 seconds' >&2
cat "$work_dir/xvfb.log" >&2 || true
exit 1
