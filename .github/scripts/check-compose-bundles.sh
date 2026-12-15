#!/usr/bin/env bash
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for tag in v1.2.3 v1.2.3-rc.1; do
  bash .github/scripts/create-compose-bundles.sh "$tag" "$work/bundles"
  for image in sys_devel_env codex_ide_env cursor_ide_env code_oss_ide_env; do
    mkdir -p "$work/$image"
    tar -xzf "$work/bundles/$image-compose.tar.gz" -C "$work/$image"
    grep -Fx "IMAGE_TAG=${tag#v}" "$work/$image/.env.example"
    cp "$work/$image/.env.example" "$work/$image/.env"
    # Use a unique suffix so this test never removes a user's named volumes.
    sed -i "s/^VOLUME_SUFFIX=.*/VOLUME_SUFFIX=ci-$(basename "$work")/" "$work/$image/.env"
    DISPLAY=:99 docker compose --env-file "$work/$image/.env" -f "$work/$image/compose.yaml" config --quiet
    if [[ "${COMPOSE_RUNTIME_TEST:-0}" == 1 ]]; then
      # Use a small test image to check mounts without starting desktop apps.
      mkdir -p "$work/workspace" "$work/x11"
      touch "$work/xauthority" "$work/socket" "$work/pulse"
      cat > "$work/$image/override.yaml" <<'OVERRIDE'
services:
  ide:
    image: alpine:3.21
    entrypoint: ["/bin/sh", "-c"]
    command: ["test -d /data && test -f /tmp/ide.Xauthority && test -d /sshkeys"]
    devices: !reset []
OVERRIDE
      WORKSPACE_PATH="$work/workspace" XAUTHORITY_FILE="$work/xauthority" \
        DOCKER_SOCKET_PATH="$work/socket" PULSE_SOCKET_PATH="$work/pulse" DISPLAY=:99 \
        docker compose -p "composecheck-$image" --env-file "$work/$image/.env" \
          -f "$work/$image/compose.yaml" -f "$work/$image/override.yaml" run --rm ide
      WORKSPACE_PATH="$work/workspace" XAUTHORITY_FILE="$work/xauthority" \
        DOCKER_SOCKET_PATH="$work/socket" PULSE_SOCKET_PATH="$work/pulse" DISPLAY=:99 \
        docker compose -p "composecheck-$image" --env-file "$work/$image/.env" \
          -f "$work/$image/compose.yaml" -f "$work/$image/override.yaml" down -v
    fi
    rm -rf "$work/$image"
  done
done
if bash .github/scripts/create-compose-bundles.sh 'invalid/tag' "$work/bundles"; then
  echo 'Invalid release tag was accepted' >&2
  exit 1
fi
