---
name: image-size-optimization
description: Reduce container image size and builder disk usage while preserving runtime functionality. Use when reviewing Dockerfile layers, package upgrades, caches, or inherited dependencies.
---

# Optimize container images

## Establish a baseline

Use the latest CI results for the `main` branch as the baseline. Link to the run and match the candidate to the same image, platform and build stage. Do not rebuild the old image to obtain baseline metrics.

If the baseline is inaccessible, missing or incompatible, explain why and explicitly state “I did not compare the before-and-after image metrics.” For a partial comparison, name the images or measurements you could not compare. Report available candidate measurements separately and avoid estimating savings.

Record the available base digest, package versions, installed components, image size, largest layers, and builder disk usage. Use docker history --no-trunc and the repository's metrics scripts. Distinguish shared layers, compressed transfer size, unpacked image size and temporary builder storage. Identify required commands, offline behavior, debugging needs, startup paths and persistent data before removing anything.

## Reduce stored bytes

1. Refresh stale pinned base digests after checking provenance and platform support. Align builder and runtime snapshots where compatible. A newer base reduces files overwritten by full system upgrades. Retain the normal upgrade policy and verify the actual parent of each derived image.
2. Keep compilers and build dependencies in a separate stage. Enable a BuildKit Dockerfile frontend and install local archives through a read-only RUN --mount=type=bind,from=build,source=...,target=... mount. Deleting a COPY in a later layer leaves the original bytes behind.
3. Build shared tools once in the parent. Confirm that each supported parent supplies them before dropping redundant builds or package installs. Use the package manager's skip-installed option where appropriate, such as --needed.
4. When debug symbols are dispensable, disable split debug outputs in the builder only. Check the effective options for the exact !debug token and reject a conflicting debug token. Preserve the user's runtime compiler settings. Document lost debugging capability.
5. Clean build trees after packaging (makepkg -sc). Keep required archives until consumers finish. In each stage, clean package downloads, sync indexes, temporary files, logs and disposable user caches in the same RUN as their creation. With pacman use -Scc --noconfirm and explicitly clear residual package downloads. Preserve the installed package database and ensure subsequent transactions refresh indexes.
6. Remove regenerable installer downloads, compiled caches and profile caches after setup. Preserve installed files, configuration, user state and any required offline repair assets. Test with empty volumes and existing profiles.
7. Skip redundant dependency installs only on an exact normalized identifier and pinned version match. Refresh inventory after successful installs. Preserve unpinned update behavior, explicit pins and bounded retries. On optional inventory failure discard partial results and install normally. Keep final verification mandatory.

## Guard against regressions

- Use strict shell error handling and explicitly handle optional probes. Exercise matching, mismatched, missing and floating versions, transient and persistent failures, partial inventory output and failed final validation with a local fake CLI.
- Use named verification arrays. Comment the purpose before each loop and explain mappings and special cases inside. Match the expected archive count and package metadata per builder. Reject missing, duplicate, unexpected, unreadable and debug outputs. Account for intentional split packages and directory aliases.
- Run inherited executables after the last upgrade in every final image. Package presence alone misses shared-library failures. Exercise both fresh and supported published parents when they can differ.
- Verify installed components after cleanup with networking disabled. Separately test activation, startup, launchers, Compose and persistence as applicable. Keep verification tools outside shipped layers.
- Compare matching metrics when available, investigate unexplained package changes, and report failed or untested scenarios. Keep size reporting separate from mandatory functional checks. Update maintenance guidance when build or inheritance assumptions change.
