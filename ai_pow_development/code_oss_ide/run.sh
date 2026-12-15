#!/bin/bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 || ! -d "$1" ]]; then
    echo "Usage: $0 <workspace directory> [container name suffix]" >&2
    exit 1
fi
workspace_path=$(realpath -- "$1")
container_suffix=${2:-$(basename -- "$workspace_path")}
if [[ ! "$container_suffix" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
    echo "Container suffix must use letters, digits, underscores, dots or hyphens." >&2
    exit 1
fi
: "${DISPLAY:?Run from an X11/XWayland desktop with DISPLAY set}"
command -v xauth >/dev/null || { echo "Install xauth on the host first." >&2; exit 1; }

# Create a separate authority file so the container receives only entries for
# this display, rather than the host's entire Xauthority database.
xauth_file=$(mktemp)
# Remove the host pathname on exit; an active bind mount retains the file. This
# cleanup does not revoke the cookie or erase copies a client may have made.
trap 'rm -f -- "$xauth_file"' EXIT
# nlist selects the current display's entries from the host authority file.
# In its numeric format the first four hex digits are the address family;
# ffff (FamilyWild) helps clients match the entry despite differing hostnames.
# nmerge imports the transformed entries into the temporary authority file.
# This changes client-side matching, not the X server's authorization policy.
xauth nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$xauth_file" nmerge -
# Fail before starting a container if no authority entry was copied.
if [[ ! -s "$xauth_file" ]]; then
    echo "No Xauthority cookie found for DISPLAY=$DISPLAY." >&2
    exit 1
fi

container_name="code_oss_ide_env_${container_suffix}"
# DISPLAY identifies the server; the /tmp/.X11-unix mount gives the client a
# path to its socket. Neither one by itself authorizes access to the display.
# XAUTHORITY points the client to the separate, read-only cookie-file mount.
# The client reads the cookie and presents it during X11 connection setup; the
# server decides whether to accept it. Read-only prevents modification, not
# reading or copying the cookie. A trusted X11 client can still access the session.
# Bind the file at startup; the mount keeps it alive after pathname cleanup.
# All AI credentials are supplied at runtime or entered in the extensions' login UI.
container_id=$(docker run -d --init --shm-size=256m \
    -e DISPLAY -e XAUTHORITY=/tmp/code-oss.Xauthority \
    -e OPENAI_API_KEY -e ANTHROPIC_API_KEY -e CLAUDE_CODE_OAUTH_TOKEN \
    --add-host=host.docker.internal:host-gateway \
    --mount type=bind,src=/tmp/.X11-unix,dst=/tmp/.X11-unix,readonly \
    --mount "type=bind,src=${xauth_file},dst=/tmp/code-oss.Xauthority,readonly" \
    --mount "type=bind,src=${workspace_path},dst=/data" \
    --mount type=volume,src=code_oss_ide_env.sshkeys.volume,dst=/sshkeys \
    --mount "type=volume,src=code_oss_ide_env.settings.volume,dst=/root/.config/Code - OSS" \
    --mount type=volume,src=code_oss_ide_env.continue.volume,dst=/root/.continue \
    --mount type=volume,src=code_oss_ide_env.codex.volume,dst=/root/.codex \
    --mount type=volume,src=code_oss_ide_env.claude.volume,dst=/root/.claude \
    --mount type=volume,src=code_oss_ide_env.opencode_config.volume,dst=/root/.config/opencode \
    --mount type=volume,src=code_oss_ide_env.opencode_data.volume,dst=/root/.local/share/opencode \
    --mount type=volume,src=code_oss_ide_env.opencode_state.volume,dst=/root/.local/state/opencode \
    --tmpfs /tmp:rw,nosuid,nodev \
    --name "$container_name" \
    "${CODE_OSS_IMAGE:-is140608/code_oss_ide_env:latest}" /data)
docker logs "$container_id"
echo "Started $container_name"
