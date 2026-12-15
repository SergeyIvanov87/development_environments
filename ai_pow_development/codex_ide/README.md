# Create SSH keys volume

LOCAL_HOST_SSHKEYS_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_SSHKEYS_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_SSHKEYS_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_SSHKEYS_MOUNT_POINT} -o o=bind codec_ide_env.sshkeys.volume


# To keep browser data persistent

LOCAL_HOST_BROWSER_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_BROWSER_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_BROWSER_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_BROWSER_MOUNT_POINT} -o o=bind codec_ide_env.browser.data.volume

# To keep codex data persistent

LOCAL_HOST_CODEX_MOUNT_POINT=<Absolute path to a local host mount point> && mkdir -p ${LOCAL_HOST_CODEX_MOUNT_POINT} && chmod 777 ${LOCAL_HOST_CODEX_MOUNT_POINT} && docker volume create -d local -o type=none -o device=${LOCAL_HOST_CODEX_MOUNT_POINT} -o o=bind codec_ide_env.codex.data.volume


# To build

docker buildx build -f ai_pow_development/codex_ide/Dockerfile -t is140608/codex_ide_env:latest .

# To run

ai_pow_development/codex_ide/run.sh <your git repo or other workspace> <container name suffix> [volume suffix]

# Host Docker socket

The launch script mounts the host Docker socket at `/var/run/docker.sock` in the container. `DOCKER_SOCKET_PATH` selects the host socket and defaults to `/run/user/1000/docker.sock`. The container needs a Docker client to use it; socket access grants control over the host Docker daemon.

On the host, check the active Docker endpoint with:

```sh
printf '%s\n' "${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}"
```

For a `unix://` endpoint, use the absolute path after `unix://`. For example:

```sh
DOCKER_SOCKET_PATH=/var/run/docker.sock ai_pow_development/codex_ide/run.sh /absolute/path/to/workspace my-container
```

The endpoint must be a local Unix socket accessible to the Docker daemon running the container. Remote TCP or SSH endpoints cannot be mounted as a local socket.

The same `DOCKER_SOCKET_PATH` setting applies to `run_shared_volumes.sh`.

## Volume isolation

The optional third launcher argument is a volume suffix. A nonempty suffix is
appended to every mounted volume name with an underscore; omit it or pass an
empty string to use the existing names. Choose distinct suffixes for isolated
containers, or the same suffix to share data. Existing volumes are reused as-is.
Missing volumes are created as local bind-backed volumes under
`WORKSPACE_PATH/../volumes_<container name suffix>/<volume name>`. The workspace
directory must exist, and Docker must be able to access the host paths. New
directories are given mode 777, as in the volume setup above.
