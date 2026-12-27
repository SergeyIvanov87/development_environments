#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
[[ $# == 1 && -d $1 ]] || { echo "Usage: $0 BACKUP_DIRECTORY" >&2; exit 2; }
backup=$(cd -- "$1" && pwd)
compose_file=${LITELLM_COMPOSE_FILE:-$base/docker-compose.yml}
config_file=${LITELLM_CONFIG_FILE:-$base/litellm.ai/config.yaml}
compose=(docker compose -f "$compose_file")
(cd "$backup" && sha256sum -c SHA256SUMS)
for file in litellm-db.sql.gz chatgpt.tar.gz copilot.tar.gz; do gzip -t "$backup/$file"; done
lite=$("${compose[@]}" ps -q litellm)
db=$("${compose[@]}" ps -q db)
[[ -n $lite && -n $db ]] || { echo 'LiteLLM and PostgreSQL must be running.' >&2; exit 1; }
for key in LITELLM_MASTER_KEY LITELLM_SALT_KEY; do
  [[ $(docker exec "$lite" printenv "$key") == "$(cat "$backup/$key")" ]] || { echo "$key differs from backup; configure the matching key and restart before restoring." >&2; exit 1; }
done
# Validate SQL in a temporary database before touching the target.
testdb="litellm_restore_check_$$"
docker exec "$db" psql -v ON_ERROR_STOP=1 -U litellm -d postgres -c "CREATE DATABASE $testdb"
cleanup() { docker exec "$db" psql -U litellm -d postgres -c "DROP DATABASE IF EXISTS $testdb WITH (FORCE)" >/dev/null 2>&1 || true; }
trap cleanup EXIT
gzip -dc "$backup/litellm-db.sql.gz" | docker exec -i "$db" psql -v ON_ERROR_STOP=1 -U litellm -d "$testdb" >/dev/null
cleanup
trap - EXIT
echo 'Creating a backup of the current data before restore...' >&2
bash "$base/backup_litellm.sh" >&2
"${compose[@]}" stop litellm
# Refuse to continue if other clients are connected to the database.
docker exec "$db" psql -v ON_ERROR_STOP=1 -U litellm -d postgres -c 'DROP DATABASE litellm'
docker exec "$db" psql -v ON_ERROR_STOP=1 -U litellm -d postgres -c 'CREATE DATABASE litellm'
gzip -dc "$backup/litellm-db.sql.gz" | docker exec -i "$db" psql -v ON_ERROR_STOP=1 -U litellm -d litellm >/dev/null
for spec in 'chatgpt:/app/.config/litellm/chatgpt' 'copilot:/app/.config/litellm/github_copilot'; do
  name=${spec%%:*}; path=${spec#*:}
  docker run --rm -i --volumes-from "$lite" alpine:3.20.6 sh -ec 'find "$1" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; tar -C "$1" -xzf -' sh "$path" < "$backup/$name.tar.gz"
done
cp -- "$backup/config.yaml" "$config_file"
"${compose[@]}" up -d litellm
echo 'Restore complete.'
