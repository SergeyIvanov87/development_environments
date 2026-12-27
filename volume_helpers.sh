#!/bin/bash
# Called with an absolute workspace, container suffix, volume suffix and volume names.
prepare_volumes() {
    local workspace=$1 container_suffix=$2 suffix=$3 name path
    shift 3
    if [[ -n "$suffix" && ! "$suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
        echo "Volume suffix must start with a letter or digit and use letters, digits, underscores, dots or hyphens." >&2
        return 1
    fi
    docker info >/dev/null || return 1
    for name in "$@"; do
        name="${name}${suffix:+_$suffix}"
        if ! docker volume inspect "$name" >/dev/null 2>&1; then
            path="$(dirname -- "$workspace")/volumes_${container_suffix}/${name}"
            mkdir -p -- "$path" && chmod 777 -- "$path" &&
                docker volume create -d local -o type=none -o "device=$path" -o o=bind "$name" >/dev/null || return 1
        fi
    done
}
