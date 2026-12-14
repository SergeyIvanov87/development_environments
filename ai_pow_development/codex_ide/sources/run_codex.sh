#!/bin/bash

codex-desktop --no-sandbox
#codex-desktop danger-full-access
killall electron
ps -ef | grep electron | cut -F 2 | xargs kill -9
