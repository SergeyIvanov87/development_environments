#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
compose_file=${LITELLM_COMPOSE_FILE:-$base/docker-compose.yml}
backup_root=${LITELLM_BACKUP_ROOT:-$base/backups/litellm}
compose=(docker compose -f "$compose_file")
mkdir -p -- "$backup_root"
tmp=$(mktemp -d "$backup_root/.backup.XXXXXXXX")
cleanup() { if [[ -d $tmp ]]; then echo "Incomplete backup retained at $tmp" >&2; fi; }
trap cleanup EXIT
lite=$("${compose[@]}" ps -q litellm)
db=$("${compose[@]}" ps -q db)
[[ -n $lite && -n $db ]] || { echo 'LiteLLM and PostgreSQL must be running.' >&2; exit 1; }
echo 'Backing up database and authentication volumes...' >&2
docker exec "$db" pg_dump -U litellm -d litellm --no-owner --no-acl | gzip > "$tmp/litellm-db.sql.gz"
gzip -t "$tmp/litellm-db.sql.gz"
docker cp "$lite:/app/litellm/config.yaml" "$tmp/config.yaml"
for key in LITELLM_MASTER_KEY LITELLM_SALT_KEY; do
  docker exec "$lite" printenv "$key" > "$tmp/$key"
  [[ -s $tmp/$key ]] || { echo "Missing $key" >&2; exit 1; }
done
for spec in 'chatgpt:/app/.config/litellm/chatgpt' 'copilot:/app/.config/litellm/github_copilot'; do
  name=${spec%%:*}; path=${spec#*:}
  docker run --rm --volumes-from "$lite" alpine:3.20.6 tar -C "$path" -czf - . > "$tmp/$name.tar.gz"
  gzip -t "$tmp/$name.tar.gz"
done
(cd "$tmp" && sha256sum litellm-db.sql.gz config.yaml LITELLM_MASTER_KEY LITELLM_SALT_KEY chatgpt.tar.gz copilot.tar.gz > SHA256SUMS)
final="$backup_root/$(date -u +%Y%m%dT%H%M%SZ)-${tmp##*.backup.}"
mv -- "$tmp" "$final"
echo "Backup saved to $final" >&2
printf '%s\n' "$final"
