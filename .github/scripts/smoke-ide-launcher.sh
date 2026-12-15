#!/usr/bin/env bash
set -euo pipefail

image=$1
suffix="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
case "$image" in
  sys_devel_env) launcher=system_development/run.sh; container="sys_devel_env_cont_$suffix"; ssh_volume=sys_devel_env.sshkeys.volume ;;
  codex_ide_env) launcher=ai_pow_development/codex_ide/run.sh; container="codex_ide_env_$suffix"; ssh_volume="codec_ide_env.sshkeys.volume_$suffix" ;;
  cursor_ide_env) launcher=ai_pow_development/cursor_ide/run.sh; container="cursor_ide_env_$suffix"; ssh_volume="sys_devel_env.sshkeys.volume_$suffix" ;;
  *) echo "Unknown image: $image" >&2; exit 1 ;;
esac
work_dir=$(mktemp -d "${RUNNER_TEMP}/ide-smoke.XXXXXX")
xvfb_pid=
cleanup() {
  result=$?
  echo "Smoke-test exit code: $result"
  docker logs "$container" 2>&1 || true
  docker top "$container" || true
  docker rm -f "$container" >/dev/null 2>&1 || true
  docker volume rm "$ssh_volume" >/dev/null 2>&1 || true
  case "$image" in
    sys_devel_env) docker volume rm sys_devel_env.browser.data.volume >/dev/null 2>&1 || true ;;
    codex_ide_env) docker volume rm "codec_ide_env.browser.data.volume_$suffix" "codec_ide_env.codex.data.volume_$suffix" >/dev/null 2>&1 || true ;;
    cursor_ide_env) docker volume rm "cursor_ide_env.browser.data.volume_$suffix" "cursor_ide_env.cursor.data.volume_$suffix" >/dev/null 2>&1 || true ;;
  esac
  [[ -z "$xvfb_pid" ]] || kill "$xvfb_pid" 2>/dev/null || true
  rm -rf "$work_dir"
}
trap cleanup EXIT
mkdir -p "$work_dir/workspace" "$work_dir/ssh" "$work_dir/bin"
ssh-keygen -q -t ed25519 -N '' -f "$work_dir/ssh/github_sshkey"
docker volume create -d local -o type=none -o "device=$work_dir/ssh" -o o=bind "$ssh_volume" >/dev/null
export DISPLAY=:99
Xvfb "$DISPLAY" -screen 0 1280x800x24 -nolisten tcp -ac >"$work_dir/xvfb.log" 2>&1 &
xvfb_pid=$!
for attempt in {1..30}; do
  [[ -S /tmp/.X11-unix/X99 ]] && break
  kill -0 "$xvfb_pid"
  sleep 1
done
test -S /tmp/.X11-unix/X99
export DOCKER_SOCKET_PATH="$work_dir/mock.sock"
python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' "$DOCKER_SOCKET_PATH"
# Hosted runners may have neither GPU nor audio devices. Preserve every other
# docker argument and use real devices when available.
real_docker=$(command -v docker)
export real_docker
cat > "$work_dir/bin/docker" <<'WRAPPER'
#!/usr/bin/env bash
args=()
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
bash "$launcher" "$work_dir/workspace" "$suffix"
# Check the actual executable name, not the run_cmd_forever shell wrapper.
# Electron package executable names are truncated to 15 characters in comm.
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
  [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || { echo 'Container stopped' >&2; exit 1; }
  processes=$(docker exec "$container" ps -eo comm=,args=) || processes=
  printf '%s\n' "$processes"
  geany=false; app=false
  grep -Eq '^ *geany([[:space:]]|$)' <<< "$processes" && geany=true
  case "$image" in
    sys_devel_env) app=true ;;
    codex_ide_env) grep -Eiq '^ *(codex-desktop|codex|electron)([[:space:]]|$)' <<< "$processes" && app=true ;;
    cursor_ide_env) grep -Eiq '^ *(cursor|cursor-bin)([[:space:]]|$)' <<< "$processes" && app=true ;;
  esac
  if [[ "$geany" == true && "$app" == true ]]; then
    echo "Expected application processes are running"
    exit 0
  fi
  sleep 3
done
echo 'Expected application processes did not start within 180 seconds' >&2
cat "$work_dir/xvfb.log" >&2 || true
exit 1
