#!/usr/bin/env bash
set -euo pipefail

# Give this test its own container and volumes.
suffix="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
container="codex_ide_env_$suffix"
ssh_volume="codec_ide_env.sshkeys.volume_$suffix"
work_dir=$(mktemp -d "${RUNNER_TEMP}/ide-smoke.XXXXXX")
xvfb_pid=
# Print diagnostics and remove the test resources.
cleanup() {
  result=$?
  echo "Smoke-test exit code: $result"
  docker logs "$container" 2>&1 || true
  docker top "$container" || true
  docker rm -f "$container" >/dev/null 2>&1 || true
  docker volume rm "$ssh_volume" >/dev/null 2>&1 || true
  docker volume rm "codec_ide_env.browser.data.volume_$suffix" "codec_ide_env.codex.data.volume_$suffix" >/dev/null 2>&1 || true
  [[ -z "$xvfb_pid" ]] || kill "$xvfb_pid" 2>/dev/null || true
  # Container processes can create root-owned files in these test volumes.
  if ! sudo rm -rf -- "$work_dir"; then
    echo "Could not remove test directory: $work_dir" >&2
    [[ $result -ne 0 ]] || result=1
  fi
  exit "$result"
}
trap cleanup EXIT
# Provide a temporary key so startup does not ask to create one.
mkdir -p "$work_dir/workspace" "$work_dir/ssh" "$work_dir/bin"
ssh-keygen -q -t ed25519 -N '' -f "$work_dir/ssh/github_sshkey"
docker volume create -d local -o type=none -o "device=$work_dir/ssh" -o o=bind "$ssh_volume" >/dev/null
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
# Provide a socket to mount; no Docker API is needed in the container.
export DOCKER_SOCKET_PATH="$work_dir/mock.sock"
python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' "$DOCKER_SOCKET_PATH"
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
bash ai_pow_development/codex_ide/run.sh "$work_dir/workspace" "$suffix"
# Check the actual executable name, not the run_cmd_forever shell wrapper.
# Match the Codex desktop executable, not unrelated Electron processes.
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
  [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || { echo 'Container stopped' >&2; exit 1; }
  processes=$(docker exec "$container" ps -eo comm=,args=) || processes=
  printf '%s\n' "$processes"
  if grep -Eq '^ *geany([[:space:]]|$)' <<< "$processes" &&
    grep -Eq '^ *ChatGPT[[:space:]]+/opt/codex-desktop/ChatGPT([[:space:]]|$)' <<< "$processes"; then
    echo "Expected application processes are running"
    exit 0
  fi
  sleep 3
done
echo 'Expected application processes did not start within 180 seconds' >&2
cat "$work_dir/xvfb.log" >&2 || true
exit 1
