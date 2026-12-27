#!/usr/bin/env bash
set -euo pipefail

exec bash "$(dirname -- "${BASH_SOURCE[0]}")/smoke-desktop-launcher.sh" sys_devel_env "${1:-run.sh}"
