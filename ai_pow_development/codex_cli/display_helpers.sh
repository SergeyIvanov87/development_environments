# Source from a foreground, auto-removed display launcher.
prepare_xauthority() {
  : "${DISPLAY:?Run from an X11/XWayland desktop with DISPLAY set}"
  command -v xauth >/dev/null || { echo "Install xauth on the host first." >&2; return 1; }

  xauth_file=$(mktemp "${TMPDIR:-/tmp}/codex-cli-xauthority.XXXXXX")
  trap 'rm -f -- "$xauth_file"' EXIT
  # FamilyWild lets clients match the cookie under the container hostname.
  xauth nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$xauth_file" nmerge -
  if [[ ! -s "$xauth_file" ]]; then
    echo "No Xauthority cookie found for DISPLAY=$DISPLAY." >&2
    return 1
  fi
}
