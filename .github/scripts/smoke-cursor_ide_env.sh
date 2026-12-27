#!/usr/bin/env bash
set -euo pipefail

exec bash "$(dirname -- "${BASH_SOURCE[0]}")/smoke-desktop-launcher.sh" cursor_ide_env
