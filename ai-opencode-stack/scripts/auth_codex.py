#!/usr/bin/env python3
"""Coordinate device login for a running LiteLLM container."""

import argparse
import queue
import re
import subprocess
import sys
import threading
import webbrowser

DEVICE_URL = "https://auth.openai.com/codex/device"
CODE_PATTERN = re.compile(r"\bEnter\s+code\s*:\s*([A-Za-z0-9-]+)", re.IGNORECASE)

# Closing docker exec's stdin stops the login inside the container as well.
AUTH_COMMAND = """
import os, sys, threading
def watch_parent():
    while os.read(0, 4096):
        pass
    os._exit(1)
threading.Thread(target=watch_parent, daemon=True).start()
from litellm.llms.chatgpt.authenticator import Authenticator
Authenticator().get_access_token()
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    print("Connecting to LiteLLM and waiting for a device code (Ctrl+C to cancel)...", flush=True)
    auth = subprocess.Popen(
        ["docker", "exec", "-i", "litellm-container", "python", "-u", "-c", AUTH_COMMAND],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, bufsize=1,
    )
    lines = queue.Queue()

    def read_output():
        try:
            for line in auth.stdout:
                lines.put(line)
        finally:
            lines.put(None)

    threading.Thread(target=read_output, daemon=True).start()
    try:
        while True:
            try:
                line = lines.get(timeout=30)
            except queue.Empty:
                print("Still waiting for LiteLLM. A recent device-code attempt may cause a cooldown.", flush=True)
                continue
            if line is None:
                status = auth.wait()
                if status == 0:
                    print("LiteLLM is already authenticated.")
                return status
            print(line, end="", flush=True)
            match = CODE_PATTERN.search(line)
            if match:
                break

        try:
            opened = webbrowser.open(DEVICE_URL, new=2)
        except webbrowser.Error:
            opened = False
        if not opened:
            print(f"Could not open a browser automatically. Open {DEVICE_URL} manually.", flush=True)
        print("Enter the code printed above in your browser and complete sign-in.", flush=True)
        print("Waiting for LiteLLM to finish authentication...", flush=True)
        while True:
            line = lines.get()
            if line is None:
                break
            print(line, end="", flush=True)
        status = auth.wait()
        if status == 0:
            print("LiteLLM authentication completed.")
        return status
    finally:
        if auth.poll() is None:
            auth.stdin.close()
            try:
                auth.wait(timeout=5)
            except subprocess.TimeoutExpired:
                auth.terminate()
                auth.wait()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\nAuthentication cancelled.", file=sys.stderr)
        sys.exit(130)
    except (OSError, subprocess.CalledProcessError) as exc:
        print(f"Authentication failed: {exc}", file=sys.stderr)
        sys.exit(1)
