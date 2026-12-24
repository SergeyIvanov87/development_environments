#!/bin/bash

./litellm.ai/configure-default.sh

docker compose -f docker-compose.yml build
