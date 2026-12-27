#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo -e "Usage: $0 <volume_suffix> <extra program> [extra program params]. Available: geany, firefox" >&2
  exit 1
fi

suffix=${1}
if [[ ! "$suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
  echo "Invalid container name suffix." >&2
  exit 1
fi

program=${2}

params=
if [[ $# -ge 3 ]]; then
    if [[ ! -z ${3} ]]; then
        params=${3}
    fi
fi

xhost +local:
exec docker exec -d "codex_cli_env_$suffix" ${program} ${params}
