# Codex CLI development environment

This image extends `sys_devel_env` with the Codex CLI and GitHub CLI. It does not install Codex Desktop. The inherited base includes the system development tools and desktop applications.

Build from the repository root:

```sh
docker build -f ai_pow_development/codex_cli/Dockerfile -t is140608/codex_cli_env:latest .
```

Start an interactive Codex session with an existing workspace:

```sh
ai_pow_development/codex_cli/run.sh /absolute/path/to/workspace [container-name-suffix] [volume-suffix]
```

SSH keys at `/sshkeys`, Firefox data at `/root/.config/mozilla/firefox`, and Codex configuration and authentication at `/root/.codex` persist in separate named volumes. The CLI entrypoint does not automatically register SSH keys or launch Firefox; the mounts preserve files for tools you run in the environment. The volume suffix defaults to the container suffix (itself defaulting to the workspace directory name). Use the same suffix to share state or an empty third argument for the unsuffixed volume. Missing volumes are created under the workspace's parent directory, following the other launchers. The container is removed when Codex exits.

For a version-pinned Compose configuration, download `codex_cli_env-compose.tar.gz` from the matching [GitHub release](https://github.com/SergeyIvanov87/development_environments/releases).

## Running desktop applications

Use `run_display.sh` or `run_display_docker_socket.sh` in place of `run.sh` with the same arguments. Run from an X11 or XWayland session with `DISPLAY` set and `xauth` installed on the host. The launcher copies the current display's Xauthority entries into a private, read-only bind mount and removes the host copy when Docker returns.

From another terminal, launch a program in the running container. Use the same container name suffix you used to start it.

```sh
ai_pow_development/codex_cli/exec_display_extra.sh project geany '/data/my file.cpp'
```

## Publishing releases

Publishing a GitHub release with a semantic version tag (for example `v1.2.3`) builds and pushes `is140608/codex_cli_env:1.2.3` to Docker Hub, alongside the other images. The workflow also uploads the version-pinned Compose bundle and publishes an image attestation. It uses the repository's `DOCKER_USERNAME` and `DOCKER_PASSWORD` secrets. Creating a Git tag alone does not trigger the release workflow; publish the GitHub release for that tag.
