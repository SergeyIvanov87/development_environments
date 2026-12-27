#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/smoke-helpers.sh"

image=${1:?Pass the image name}
case "$image" in
  sys_devel_env|codex_ide_env|cursor_ide_env) export IMAGE_TAG=latest ;;
  code_oss_ide_env) export IMAGE_TAG=ci ;;
  *) echo "Unknown image: $image" >&2; exit 1 ;;
esac
work=$(mktemp -d "${RUNNER_TEMP}/compose-image.XXXXXX")
export VOLUME_SUFFIX="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
export WORKSPACE_PATH="$work/workspace" XAUTHORITY_FILE="$work/xauthority"
export DOCKER_SOCKET_PATH="$work/docker.sock" PULSE_SOCKET_PATH="$work/pulse.sock" DISPLAY=:99
project="compose-smoke-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
config="compose/$image/compose.yaml"
xvfb_pid=
compose() { docker compose -p "$project" -f "$config" -f "$work/override.yaml" "$@"; }
cleanup() {
  result=$?
  if [[ -f "$work/override.yaml" ]]; then
    compose logs --no-color || true
    if [[ "$result" -ne 0 ]]; then
      compose exec -T ide bash -c 'find "$HOME/.config/Code - OSS/logs" -type f -name "*.log" -print -exec tail -n 50 {} \;' || true
      cat "$work/xvfb.log" 2>/dev/null || true
    fi
    compose down -v --remove-orphans || true
  fi
  [[ -z "$xvfb_pid" ]] || kill "$xvfb_pid" 2>/dev/null || true
  # The root user inside the image can create files in the workspace.
  sudo rm -rf -- "$work" || result=1
  exit "$result"
}
trap cleanup EXIT
mkdir -p "$WORKSPACE_PATH" "$work/ssh"
# Xvfb uses a host-specific cookie; the container needs a wildcard entry.
server_auth="$work/server-xauthority"
touch "$server_auth" "$XAUTHORITY_FILE" "$PULSE_SOCKET_PATH"
chmod 600 "$server_auth" "$XAUTHORITY_FILE"
xauth -f "$server_auth" add "$DISPLAY" MIT-MAGIC-COOKIE-1 "$(mcookie)"
xauth -f "$server_auth" nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$XAUTHORITY_FILE" nmerge -
test -s "$XAUTHORITY_FILE"
start_smoke_xvfb "$work/xvfb.log" -auth "$server_auth"
create_mock_socket "$DOCKER_SOCKET_PATH"
ssh-keygen -q -t ed25519 -N '' -f "$work/ssh/github_sshkey"
create_smoke_kitty_wrapper "$work/kitty"
# Hosted runners lack desktop hardware. All other Compose settings stay intact.
cat > "$work/override.yaml" <<EOF_OVERRIDE
services:
  ide:
    pull_policy: never
    devices: !reset []
    volumes:
      - type: bind
        source: $work/ssh
        target: /sshkeys
      - type: bind
        source: $work/kitty
        target: /usr/local/bin/kitty
        read_only: true
EOF_OVERRIDE
compose up -d --no-build
container=$(compose ps -q ide)
test -n "$container"
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
  [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || { echo 'Container stopped' >&2; exit 1; }
  processes=$(docker exec "$container" ps -eo comm=,args=) || processes=
  case "$image" in
    sys_devel_env|codex_ide_env|cursor_ide_env)
      if desktop_processes_running "$image" "$processes"; then exit 0; fi
      ;;
    code_oss_ide_env)
      status=$(timeout 10s docker exec "$container" code --status 2>&1) || status_exit=$?
      if grep -Eiq '(^|[[:space:]])(extension-host|extensionHost)([[:space:]]|$)' <<< "$status" && [[ "${status_exit:-0}" == 0 ]]; then exit 0; fi
      echo "Code OSS status: ${status:-no output}"
      unset status_exit
      ;;
  esac
  sleep 3
done
printf '%s\n' "$processes"
cat "$work/xvfb.log"
echo "Desktop process did not start within 180 seconds" >&2
exit 1
