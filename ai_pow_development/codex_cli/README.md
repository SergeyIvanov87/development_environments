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

Codex configuration and authentication persist in a named volume. The volume suffix defaults to the container suffix (itself defaulting to the workspace directory name). Use the same suffix to share state or an empty third argument for the unsuffixed volume. Missing volumes are created under the workspace's parent directory, following the other launchers. The container is removed when Codex exits.

For a version-pinned Compose configuration, download `codex_cli_env-compose.tar.gz` from the matching [GitHub release](https://github.com/SergeyIvanov87/development_environments/releases).
