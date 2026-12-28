#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <container name suffix> <program> [args...]. Available: geany, firefox" >&2
  exit 1
fi

suffix=$1
if [[ ! "$suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
  echo "Invalid container name suffix." >&2
  exit 1
fi

shift
exec docker exec -d "codex_cli_env_$suffix" "$@"
