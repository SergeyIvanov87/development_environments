# Create SSH keys volume

LOCAL_HOST_SSHKEYS_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_SSHKEYS_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_SSHKEYS_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_SSHKEYS_MOUNT_POINT} -o o=bind cursor_ide_env.sshkeys.volume


# To keep browser data persistent

LOCAL_HOST_BROWSER_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_BROWSER_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_BROWSER_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_BROWSER_MOUNT_POINT} -o o=bind cursor_ide_env.browser.data.volume

# To keep codex data persistent

LOCAL_HOST_CODEX_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_CODEX_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_CODEX_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_CODEX_MOUNT_POINT} -o o=bind cursor_ide_env.cursor.data.volume


# To build

docker buildx build -f ai_pow_development/cursor_ide/Dockerfile -t is140608/cursor_ide_env:latest .

# To run

ai_pow_development/cursor_ide/run.sh <your git repo or other workspace> <container name suffix> [volume suffix]

# Host Docker socket

The launch script mounts the host Docker socket at `/var/run/docker.sock` in the container. `DOCKER_SOCKET_PATH` selects the host socket and defaults to `/run/user/1000/docker.sock`. The container needs a Docker client to use it; socket access grants control over the host Docker daemon.

On the host, check the active Docker endpoint with:

```sh
printf '%s\n' "${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}"
```

For a `unix://` endpoint, use the absolute path after `unix://`. For example:

```sh
DOCKER_SOCKET_PATH=/var/run/docker.sock ai_pow_development/cursor_ide/run.sh /absolute/path/to/workspace my-container
```

The endpoint must be a local Unix socket accessible to the Docker daemon running the container. Remote TCP or SSH endpoints cannot be mounted as a local socket.

## Volume isolation

The optional third launcher argument is a volume suffix. By default it is the
container name suffix, so differently named containers use separate volumes.
Pass the same explicit suffix to share volumes, or pass an empty string (`""`)
to use the original unsuffixed names. Existing volumes are reused as-is.
Missing volumes are created as local bind-backed volumes under
`WORKSPACE_PATH/../volumes_<container name suffix>/<volume name>`. The workspace
directory must exist, and Docker must be able to access the host paths. New
directories are given mode 777, as in the volume setup above.

## Compose release bundle

Download the image's `*-compose.tar.gz` bundle from the matching
[GitHub release](https://github.com/SergeyIvanov87/development_environments/releases).
It contains a version-pinned Compose file and setup instructions. Image metadata
also contains the direct bundle URL in `org.opencontainers.image.compose.bundle`.

The launcher now uses `cursor_ide_env.sshkeys.volume` (with the selected suffix) instead of `sys_devel_env.sshkeys.volume`. Existing keys in the old volume are not copied automatically; move or reuse them deliberately if needed.
