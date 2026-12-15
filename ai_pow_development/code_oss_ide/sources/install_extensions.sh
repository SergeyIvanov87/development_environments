#!/bin/bash
set -euo pipefail

sources_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
while IFS= read -r extension || [[ -n "$extension" ]]; do
    [[ -z "$extension" || "$extension" == \#* ]] && continue
    installed_ok=false
    for attempt in 1 2 3; do
        if code --install-extension "$extension" --force; then
            installed_ok=true
            break
        fi
        echo "Install failed for $extension (attempt $attempt/3)" >&2
        if (( attempt < 3 )); then sleep "$((attempt * 5))"; fi
    done
    if [[ "$installed_ok" != true ]]; then
        echo "Could not install required extension: $extension" >&2
        exit 1
    fi
done < "${sources_dir}/extensions.txt"

# Some CLI failures only emit a message. Fail the build on a missing extension.
installed=$(code --list-extensions --show-versions | tr '[:upper:]' '[:lower:]')
while IFS= read -r extension || [[ -n "$extension" ]]; do
    [[ -z "$extension" || "$extension" == \#* ]] && continue
    if ! grep -Fxiq -- "$extension" <<< "$installed"; then
        echo "Required extension was not installed: $extension" >&2
        exit 1
    fi
done < "${sources_dir}/extensions.txt"
