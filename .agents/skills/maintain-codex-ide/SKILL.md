---
name: maintain-codex-ide
description: Maintain or extend this repository's Codex Desktop IDE container, launcher, CI checks, Compose bundle, or release workflow.
---

# Maintain the Codex IDE container

Follow the shared [build-container skill](../build-container/SKILL.md), with the existing image-specific conventions below taking precedence when the general instructions describe creating a new image. Work within the requested scope.

- The image lives in `ai_pow_development/codex_ide`, is published as `is140608/codex_ide_env`, and extends the configurable `BASE_IMAGE` (`sys_devel_env` by default, which provides `yay`). Its AUR build stage builds `codex-desktop-linux` (with `!debug` in `makepkg.conf`); `pinned-deb.patch` is part of that build. Preserve the desktop entrypoint and services unless the task calls for changing them.
- Keep `/data`, `/sshkeys`, Firefox data, and `/root/.codex` aligned across the Dockerfile, launcher and `compose/codex_ide_env`. The launcher uses the existing `codec_ide_env` volume prefix; do not silently rename it or imply the differently named Compose volumes are shared. Document and plan any migration of existing data.
- Keep the matrix build, image metrics, launcher and desktop smoke checks, Compose bundle checks, and Docker Hub release build, base verification, push and attestation integrated as described in the shared skill. `.github/scripts/smoke-codex_ide_env.sh` and `smoke-compose-image.sh` check application startup; they do not establish that each volume persists across sessions. When working on persistence, add or run targeted checks that write and reread data across separate containers without touching user volumes.
- Preserve the image-specific README and Compose instructions, and describe any changed dependencies, mounts or behavior. Do not publish a release unless requested.
