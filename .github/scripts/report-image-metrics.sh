#!/bin/bash
# Observation only: collect each metric independently and never fail the build.
set -u
image=${1:?usage: report-image-metrics.sh IMAGE}

report() {
    local label=$1
    shift
    echo "::group::$label"
    if ! "$@"; then
        echo "::warning::Could not collect $label for $image"
    fi
    echo "::endgroup::"
}

report "Docker version" docker version
report "Docker storage driver" docker info --format 'Driver={{.Driver}} DriverStatus={{json .DriverStatus}}'
report "Image identity, size and layers" docker image inspect "$image" --format 'ID={{.Id}} Size={{.Size}} bytes Layers={{json .RootFS.Layers}}'
report "Image history" docker image history --no-trunc "$image"
report "Docker storage usage" docker system df -v
