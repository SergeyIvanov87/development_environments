#!/usr/bin/env bash
set -euo pipefail

work=$(mktemp -d "${RUNNER_TEMP}/codex-cli-compose.XXXXXX")
export IMAGE_TAG=ci
export VOLUME_SUFFIX="ci-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
export WORKSPACE_PATH="$work/workspace"
project="codex-cli-smoke-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
compose() { docker compose -p "$project" -f compose/codex_cli_env/compose.yaml "$@"; }
cleanup() {
  result=$?
  compose down -v --remove-orphans || true
  sudo rm -rf -- "$work" || result=1
  exit "$result"
}
trap cleanup EXIT
mkdir -p "$WORKSPACE_PATH"
printf 'compose workspace test\n' > "$WORKSPACE_PATH/marker"

# Exercise the configured entrypoint, workspace mount, and persistent volume.
compose run --rm -T --pull never codex --version
compose run --rm -T --pull never --entrypoint bash codex -ec \
  'test "$(cat /data/marker)" = "compose workspace test"; for dir in /root/.codex /sshkeys /root/.config/mozilla/firefox; do echo persisted > "$dir/compose-marker"; done'
compose run --rm -T --pull never --entrypoint bash codex -ec \
  'for dir in /root/.codex /sshkeys /root/.config/mozilla/firefox; do test "$(cat "$dir/compose-marker")" = persisted; done'
