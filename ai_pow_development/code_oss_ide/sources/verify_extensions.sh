#!/bin/bash
# Verify exact pinned versions, or any installed version for unpinned entries.
set -euo pipefail

sources_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
installed=$(code --list-extensions --show-versions | tr '[:upper:]' '[:lower:]')
echo "Installed extension versions:"
printf '%s\n' "$installed" | sort

while IFS= read -r extension || [[ -n "$extension" ]]; do
    [[ -z "$extension" || "$extension" == \#* ]] && continue
    extension_spec=${extension%@}
    normalized=${extension_spec,,}
    found=false
    if [[ "$normalized" == *@* ]]; then
        if grep -Fxiq -- "$normalized" <<< "$installed"; then found=true; fi
    else
        while IFS= read -r installed_extension; do
            if [[ "$installed_extension" == "$normalized"@?* ]]; then
                found=true
                break
            fi
        done <<< "$installed"
    fi
    if [[ "$found" != true ]]; then
        echo "Required extension was not installed: $extension" >&2
        exit 1
    fi
done < "${sources_dir}/extensions.txt"
