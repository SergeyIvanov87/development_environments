#!/bin/bash
set -euo pipefail

sources_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
installed_extensions=$(code --list-extensions --show-versions | tr '[:upper:]' '[:lower:]')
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
            installed_extensions=$(code --list-extensions --show-versions | tr '[:upper:]' '[:lower:]')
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
