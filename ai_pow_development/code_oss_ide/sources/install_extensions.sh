#!/bin/bash
set -euo pipefail

sources_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Enumeration only avoids redundant installs. Discard partial or stale results on failure.
refresh_extensions() {
    if ! installed_extensions=$(code --list-extensions --show-versions | tr '[:upper:]' '[:lower:]'); then
        echo "Cannot list extensions, continuing with normal installation" >&2
        installed_extensions=""
    fi
}

refresh_extensions
while IFS= read -r extension || [[ -n "$extension" ]]; do
    [[ -z "$extension" || "$extension" == \#* ]] && continue
    # A trailing @ means latest, just like an entry without @.
    extension_spec=${extension%@}
    if [[ "$extension_spec" == *@* ]] && grep -Fxiq -- "$extension_spec" <<< "$installed_extensions"; then
        echo "Extension already installed: $extension_spec"
        continue
    fi
    installed_ok=false
    for attempt in 1 2 3; do
        if code --install-extension "$extension_spec" --force; then
            installed_ok=true
            refresh_extensions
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

# Some CLI failures only emit a message, so verify the installed result.
"${sources_dir}/verify_extensions.sh"
