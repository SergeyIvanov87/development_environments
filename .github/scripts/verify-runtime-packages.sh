#!/usr/bin/env bash
set -euo pipefail

package_version_verification_list=(yay act-git dbus net-tools)

# Exercise inherited binaries after the final system upgrade to catch ABI failures.
for package in "${package_version_verification_list[@]}"; do
    # Confirm package identity even when the executable has a different name.
    pacman -Q "$package"
    # Use a read-only routing query for netstat to avoid version exit-code differences.
    case "$package" in
        act-git) act --version ;;
        dbus) dbus-daemon --version ;;
        net-tools) netstat -rn ;;
        *) "$package" --version ;;
    esac
done
