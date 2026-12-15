#!/bin/bash
# Tag and push the verified local image, exposing its manifest digest to Actions.
set -euo pipefail
: "${LOCAL_IMAGE:?LOCAL_IMAGE must name the built local image}"
: "${REGISTRY_TAGS:?REGISTRY_TAGS must contain at least one destination tag}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT must name the Actions output file}"
log_file=$(mktemp)
trap 'rm -f -- "$log_file"' EXIT
first_digest=
while IFS= read -r tag || [[ -n "$tag" ]]; do
    [[ -z "$tag" ]] && continue
    echo "Publishing $LOCAL_IMAGE as $tag"
    docker image tag "$LOCAL_IMAGE" "$tag"
    docker image push "$tag" | tee "$log_file"
    digest=$(sed -nE 's/.*digest: (sha256:[0-9a-f]{64}).*/\1/p' "$log_file" | tail -n 1)
    if [[ -z "$digest" ]]; then
        echo "Could not determine pushed digest for $tag" >&2
        exit 1
    fi
    if [[ -n "$first_digest" && "$digest" != "$first_digest" ]]; then
        echo "Destination tags returned different image digests" >&2
        exit 1
    fi
    first_digest=$digest
done <<< "$REGISTRY_TAGS"
[[ -n "$first_digest" ]] || { echo "No destination tags supplied" >&2; exit 1; }
printf 'digest=%s\n' "$first_digest" >> "$GITHUB_OUTPUT"
