#!/usr/bin/env bash
set -euo pipefail

# Match the version tag produced by docker/metadata-action's semver rule.
release_tag=${1:?Pass the release tag}
output_dir=${2:?Pass the output directory}
if [[ ! "$release_tag" =~ ^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$ ]]; then
  echo "Release tag must be a semantic version without build metadata: $release_tag" >&2
  exit 1
fi
image_tag=${release_tag#v}
mkdir -p "$output_dir"
output_dir=$(realpath "$output_dir")
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
for image in sys_devel_env codex_ide_env codex_cli_env cursor_ide_env code_oss_ide_env; do
  mkdir -p "$staging/$image"
  cp "compose/$image/compose.yaml" "compose/$image/README.md" "$staging/$image/"
  sed "s/^IMAGE_TAG=.*/IMAGE_TAG=$image_tag/" "compose/$image/.env.example" > "$staging/$image/.env.example"
  tar -czf "$output_dir/$image-compose.tar.gz" -C "$staging/$image" compose.yaml README.md .env.example
done
