# Shared fixtures and process checks for the smoke tests.

create_mock_socket() {
  # Only the socket inode is needed for the bind mount.
  python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' "$1"
}

start_smoke_xvfb() {
  local log=$1 attempt
  shift
  Xvfb "$DISPLAY" -screen 0 1280x800x24 -nolisten tcp "$@" >"$log" 2>&1 &
  xvfb_pid=$!
  for attempt in {1..30}; do
    [[ -S "/tmp/.X11-unix/X${DISPLAY#:}" ]] && return 0
    kill -0 "$xvfb_pid" || break
    sleep 1
  done
  if [[ ! -S "/tmp/.X11-unix/X${DISPLAY#:}" ]]; then
    cat "$log" >&2
    return 1
  fi
}

create_smoke_kitty_wrapper() {
  # Skip the terminal that waits for interactive SSH key registration.
  cat > "$1" <<'KITTY'
#!/usr/bin/env bash
if [[ "${1:-}" == --hold && "${2:-}" == */register_ssh_key.sh ]]; then
  exit 0
fi
exec /usr/bin/kitty "$@"
KITTY
  chmod +x "$1"
}

desktop_processes_running() {
  local image=$1 processes=$2
  grep -Eq '^ *geany([[:space:]]|$)' <<< "$processes" || return 1
  case "$image" in
    sys_devel_env) return 0 ;;
    codex_ide_env) grep -Eq '^ *ChatGPT[[:space:]]+/opt/codex-desktop/ChatGPT([[:space:]]|$)' <<< "$processes" ;;
    cursor_ide_env) grep -Eiq '^ *(cursor|cursor-bin)([[:space:]]|$)' <<< "$processes" ;;
    *) return 1 ;;
  esac
}
