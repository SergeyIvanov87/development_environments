#!/bin/bash

docker compose up -d && docker attach --sig-proxy=false opencode-agent
