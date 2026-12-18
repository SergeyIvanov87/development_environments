# code_oss_ide_env Compose setup

Install Docker Engine, Docker Compose v2 and `xauth` on a Linux X11/XWayland host.
Extract this bundle and run these commands from its directory. The supplied
image tag matches the release. Set `WORKSPACE_PATH` to an existing absolute
directory and `VOLUME_SUFFIX` to a unique name for this instance. Using the
same suffix shares state; choose a different Compose project name as well when
running multiple containers.

```sh
cp .env.example .env
# Edit .env and set the existing workspace and host paths.
# Generate an X11 cookie file in a persistent private directory:
install -d -m 700 "$HOME/.local/state/ide-compose"
touch "$HOME/.local/state/ide-compose/code_oss_ide_env.Xauthority"
chmod 600 "$HOME/.local/state/ide-compose/code_oss_ide_env.Xauthority"
xauth nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$HOME/.local/state/ide-compose/code_oss_ide_env.Xauthority" nmerge -
# Set XAUTHORITY_FILE in .env to the absolute path above.
docker compose -p my-project up -d
docker compose -p my-project logs -f
```

Keep the Xauthority file available for container restarts. Recreate it after
cookie rotation or a display change. Remove it when no container needs it.
X11 clients can access your desktop session; protect the cookie file. To stop
and remove the container, run `docker compose -p my-project down`. Named volumes
remain unless you explicitly remove them. SSH keys and application data may be
sensitive. Bind mounts must be accessible to the Docker daemon on the host.

Set `DOCKER_SOCKET_PATH` to the host Unix socket. Access to it grants control
over the host Docker daemon. Remote TCP and SSH endpoints cannot be mounted.

The optional host variables `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, and
`CLAUDE_CODE_OAUTH_TOKEN` are forwarded if set. The container maps
`host.docker.internal` for the configured Ollama endpoint.

Firefox browser data is stored in the named browser volume and persists between sessions using the same volume suffix.
