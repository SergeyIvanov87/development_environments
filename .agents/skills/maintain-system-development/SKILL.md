---
name: maintain-system-development
description: Maintain this repository's sys_devel_env system development base image, launcher, CI, Compose bundle, or release workflow.
---

# Maintain the system development base

Follow the shared [build-container skill](../build-container/SKILL.md), except where its instructions assume a derived image: `system_development/Dockerfile` is itself the base and builds from pinned Arch Linux images, so do not make it depend on `sys_devel_env` or verify it against itself. Work within the requested scope.

- Preserve the intentional development and desktop environment, including Firefox and Geany, unless the user requests changes. The Dockerfile builds `yay` and `act-git` in a separate stage, installs their packages in the final image, and cleans package caches. Preserve its startup behavior and OCI metadata as appropriate.
- Keep `/data`, `/sshkeys` and `/root/.config/mozilla/firefox` consistent across the Dockerfile, `system_development/run.sh` and `compose/sys_devel_env`. Inspect the actual launcher conventions before changing volume handling; do not assume they match derived images. Existing volume data must not be silently renamed or replaced.
- Preserve the system image matrix build, package and final-image metrics, launcher and desktop smoke tests, Compose bundle checks, and release push and attestation. The release workflow builds this image locally first and uses that exact image as the base for derived release images. Existing smoke checks establish startup rather than persistence of every volume; when changing persistence, add or run isolated checks across separate containers.
- Changes to the base can affect every derived image. Assess their build, startup and release dependencies and choose checks appropriate to the change. Update the base and Compose documentation when behavior changes. Do not publish a release unless requested.
