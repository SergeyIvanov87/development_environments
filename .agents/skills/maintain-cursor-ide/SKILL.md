---
name: maintain-cursor-ide
description: Maintain or extend this repository's Cursor IDE container, launcher, CI checks, Compose bundle, or release workflow.
---

# Maintain the Cursor IDE container

Follow the shared [build-container skill](../build-container/SKILL.md), with the existing image-specific conventions below taking precedence when the general instructions describe creating a new image. Work within the requested scope.

- The image lives in `ai_pow_development/cursor_ide`, is published as `is140608/cursor_ide_env`, and extends configurable `BASE_IMAGE` (`sys_devel_env` by default). Its AUR build stage builds `yay` and `cursor-bin`. Preserve the desktop entrypoint, extension setup and services unless the task calls for changing them.
- Keep `/data`, `/sshkeys`, Firefox data and `/root/.cursor` aligned in the Dockerfile, launcher and `compose/cursor_ide_env`. Check the actual launcher and CI volume names together: the launcher was changed from `sys_devel_env.sshkeys.volume` to `cursor_ide_env.sshkeys.volume`, while `.github/scripts/smoke-cursor_ide_env.sh` may still use the old name. Existing SSH keys are not automatically migrated; preserve them and document any intentional renames. Launcher and Compose volumes use different names.
- The final image installation currently leaves the pacman package cache behind. When modifying that installation, consider cleaning it in the same layer as installation, consistent with the shared skill and without removing runtime dependencies.
- Preserve the matrix build, image metrics, launcher and desktop smoke checks, Compose bundle checks, and release build, base verification, push and attestation. Existing smoke tests check startup, not persistence of each volume across sessions. When working on persistence, add or run isolated write-and-reread checks across separate containers and ensure test cleanup uses the same volume names as the launcher.
- Update the image and Compose documentation for changed dependencies, volume names and behavior. Do not publish a release unless requested.
