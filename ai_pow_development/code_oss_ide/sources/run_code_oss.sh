#!/bin/bash
set -uo pipefail

# Forward termination to the active editor (or restart delay) and exit promptly.
child_pid=
stop() {
    trap - TERM INT
    if [[ -n "$child_pid" ]]; then
        kill -TERM "$child_pid" 2>/dev/null || true
        wait "$child_pid" 2>/dev/null || true
    fi
    exit 0
}
trap stop TERM INT

while true; do
    # --wait keeps the process alive while the editor window is open.
    dbus-run-session -- code --wait --disable-dev-shm-usage "$@" &
    child_pid=$!
    result=0
    wait "$child_pid" || result=$?
    child_pid=
    echo "Code OSS exited with status $result; restarting in 2 seconds" >&2
    sleep 2 &
    child_pid=$!
    wait "$child_pid" || true
    child_pid=
done
