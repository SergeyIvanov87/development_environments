# Codex CLI Compose setup

Install Docker Engine and Docker Compose v2. Extract this bundle, copy `.env.example` to `.env`, and set `WORKSPACE_PATH` to an existing absolute directory and `VOLUME_SUFFIX` to a name for the persistent SSH keys, Firefox data, and Codex configuration volumes. The image tag matches the release.

```sh
cp .env.example .env
# Edit .env, then start an interactive session:
docker compose run --rm codex
```

Use the same volume suffix to share SSH keys, Firefox data, and Codex state between sessions. SSH keys are mounted at `/sshkeys`; the CLI does not automatically register them or launch Firefox. The workspace must be accessible to the Docker daemon. Named volumes persist after the container exits and may contain sensitive authentication data.
