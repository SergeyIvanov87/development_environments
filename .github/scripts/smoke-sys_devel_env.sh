#!/usr/bin/env bash
set -euo pipefail

# Give this test its own container and volumes.
launcher=${1:-run.sh}
suffix="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
case "$launcher" in
  run.sh) ;;
  run_docker_socket.sh) suffix+="-socket" ;;
  *) echo "Unknown sys_devel launcher: $launcher" >&2; exit 1 ;;
esac
container="sys_devel_env_cont_$suffix"
ssh_volume="sys_devel_env.sshkeys.volume_$suffix"
browser_volume="sys_devel_env.browser.data.volume_$suffix"
work_dir=$(mktemp -d "${RUNNER_TEMP}/ide-smoke.XXXXXX")
xvfb_pid=
# Print diagnostics and remove the test resources.
cleanup() {
  result=$?
  echo "Smoke-test exit code: $result"
  docker logs "$container" 2>&1 || true
  docker top "$container" || true
  docker rm -f "$container" >/dev/null 2>&1 || true
  docker volume rm "$ssh_volume" "$browser_volume" >/dev/null 2>&1 || true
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
source ./volume_helpers.sh
prepare_volumes "$work_dir/workspace" "$suffix" "$suffix" \
  sys_devel_env.sshkeys.volume sys_devel_env.browser.data.volume
ssh_dir=$(docker volume inspect --format '{{.Options.device}}' "$ssh_volume")
ssh-keygen -q -t ed25519 -N '' -f "$ssh_dir/github_sshkey"
# Run the desktop apps on a virtual display.
export DISPLAY=:99
Xvfb "$DISPLAY" -screen 0 1280x800x24 -nolisten tcp -ac >"$work_dir/xvfb.log" 2>&1 &
xvfb_pid=$!
for attempt in {1..30}; do
  [[ -S /tmp/.X11-unix/X99 ]] && break
  kill -0 "$xvfb_pid"
  sleep 1
done
test -S /tmp/.X11-unix/X99
# Startup holds a terminal open after registering the SSH key. Skip only that
# interactive terminal in this smoke test; all normal Kitty launches stay real.
cat > "$work_dir/kitty" <<'KITTY_WRAPPER'
#!/usr/bin/env bash
if [[ "${1:-}" == --hold && "${2:-}" == */register_ssh_key.sh ]]; then
  exit 0
fi
exec /usr/bin/kitty "$@"
KITTY_WRAPPER
chmod +x "$work_dir/kitty"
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
# Start the container using its normal launcher.
if [[ "$launcher" == run_docker_socket.sh ]]; then
  # Match the Codex IDE smoke test by binding a Unix socket without a Docker API.
  export DOCKER_SOCKET_PATH="$work_dir/mock.sock"
  python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' "$DOCKER_SOCKET_PATH"
fi
bash "system_development/$launcher" "$work_dir/workspace" "$suffix"
if [[ "$launcher" == run_docker_socket.sh ]]; then
  docker exec "$container" test -S /var/run/docker.sock
fi
# Check the actual executable name, not the run_cmd_forever shell wrapper.
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
  [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || { echo 'Container stopped' >&2; exit 1; }
  processes=$(docker exec "$container" ps -eo comm=,args=) || processes=
  printf '%s\n' "$processes"
  if grep -Eq '^ *geany([[:space:]]|$)' <<< "$processes"; then
    echo "Expected application processes are running"
    exit 0
  fi
  sleep 3
done
echo 'Expected application processes did not start within 180 seconds' >&2
cat "$work_dir/xvfb.log" >&2 || true
exit 1
