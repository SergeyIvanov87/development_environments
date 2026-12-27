#!/usr/bin/env bash
set -Eeuo pipefail
cd "$STACK_ROOT"
compose=(docker compose -f "$LITELLM_COMPOSE_FILE")
lite=$("${compose[@]}" ps -q litellm)
db=$("${compose[@]}" ps -q db)
for i in $(seq 1 120); do
  if curl -fsS http://litellm:4000/health/liveliness >/dev/null 2>&1; then break; fi
  if [[ $i == 120 ]]; then echo 'LiteLLM did not become ready' >&2; exit 1; fi
  sleep 2
done
curl -fsS -X POST http://litellm:4000/model/new -H 'Authorization: Bearer sk-functional-test-only' -H 'Content-Type: application/json' -d '{"model_name":"functional-test","litellm_params":{"model":"openai/gpt-test","api_key":"fake-test-key"}}' >/dev/null
docker exec "$db" psql -v ON_ERROR_STOP=1 -U litellm -d litellm -c "CREATE TABLE functional_backup_test (value text); INSERT INTO functional_backup_test VALUES ('before');"
docker run --rm --volumes-from "$lite" alpine:3.20.6 sh -ec 'printf "chatgpt-test" > /app/.config/litellm/chatgpt/test; printf "copilot-test" > /app/.config/litellm/github_copilot/test'
backup=$(bash "$STACK_ROOT/backup_litellm.sh")
docker exec "$db" psql -v ON_ERROR_STOP=1 -U litellm -d litellm -c "UPDATE functional_backup_test SET value='after'"
docker run --rm --volumes-from "$lite" alpine:3.20.6 sh -ec 'echo changed > /app/.config/litellm/chatgpt/test; echo changed > /app/.config/litellm/github_copilot/test'
bash "$STACK_ROOT/restore.sh" "$backup"
[[ $(docker exec "$db" psql -At -U litellm -d litellm -c 'SELECT value FROM functional_backup_test') == before ]]
lite=$("${compose[@]}" ps -q litellm)
docker run --rm --volumes-from "$lite" alpine:3.20.6 sh -ec '[ "$(cat /app/.config/litellm/chatgpt/test)" = chatgpt-test ]; [ "$(cat /app/.config/litellm/github_copilot/test)" = copilot-test ]'
for i in $(seq 1 120); do
  if curl -fsS -H 'Authorization: Bearer sk-functional-test-only' http://litellm:4000/model/info | grep -q functional-test; then break; fi
  if [[ $i == 120 ]]; then echo 'Restored model not found' >&2; exit 1; fi
  sleep 2
done
echo 'Functional backup and restore checks passed.'
