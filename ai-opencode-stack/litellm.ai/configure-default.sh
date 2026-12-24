#!/bin/bash

full_path=$(realpath $0)
dir_path=$(dirname $full_path)
curl -sSL https://github.com/BerriAI/litellm/raw/main/litellm/deploy/docker/docker-compose.quickstart.yml > ${dir_path}/docker-compose.quickstart.yml
printf 'LITELLM_MASTER_KEY=sk-%s\nLITELLM_SALT_KEY=sk-%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > ${dir_path}/.env
docker compose -f docker-compose.quickstart.yml build --no-cache
