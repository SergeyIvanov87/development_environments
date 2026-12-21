#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
package_archive_verification_list=("$@")
(( $# > 0 )) || exit 1

# Require exactly one release archive for each package built by this stage.
for package in "${package_archive_verification_list[@]}"; do
    # The checkout directory can use a shorter name than the package.
    directory=$package
    if [[ $package == cursor-bin ]]; then directory=cursor; fi
    archives=(/home/builduser/"$directory"-pkgbuild/*.pkg.tar.zst)
    # Reject missing, duplicate and extra outputs, including split debug packages.
    if (( ${#archives[@]} != 1 )); then
        echo "Expected one archive for $package, found ${#archives[@]}: ${archives[*]}" >&2
        exit 1
    fi
    # Read package metadata so a misleading filename cannot pass the check.
    actual=$(pacman -Qpq "${archives[0]}")
    if [[ $actual != "$package" || ${archives[0]} == *-debug-*.pkg.tar.zst ]]; then
        echo "Expected $package, found $actual in ${archives[0]}" >&2
        exit 1
    fi
    pacman -Qp "${archives[0]}"
done
