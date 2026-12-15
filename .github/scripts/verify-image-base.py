#!/usr/bin/env python3
"""Fail if the derived image does not start with the local base's layers."""
import json
import subprocess
import sys


def layers(image):
    result = subprocess.check_output(
        ["docker", "image", "inspect", "--format", "{{json .RootFS.Layers}}", image],
        text=True,
    )
    return json.loads(result)


base, derived = sys.argv[1:]
base_layers = layers(base)
derived_layers = layers(derived)
if not base_layers or derived_layers[: len(base_layers)] != base_layers:
    raise SystemExit(f"{derived} does not use all layers from local base {base}")
print(f"{derived} starts with all {len(base_layers)} layers from {base}")
